/**
 * send-push — fan a freshly inserted `notifications` row out to its audience's
 * devices via Firebase Cloud Messaging.
 *
 * Invoked by the `notifications_push` trigger in schema.sql (pg_net), which
 * posts the same envelope shape a Supabase Database Webhook would:
 *
 *   { type, table, schema, record, old_record }
 *
 * Two deliberate choices here:
 *
 *   No firebase-admin. It is a CJS Node SDK whose credential path is
 *   unreliable in the Deno edge runtime, and its failures surface at module
 *   scope where they are easy to swallow. This talks to the FCM HTTP v1
 *   endpoint directly with a service-account JWT, the same way `invite-org`
 *   talks to SMTP — no Node compatibility shim in the path.
 *
 *   No lying about success. Every failure mode that means "nothing was
 *   delivered" returns a non-2xx. The previous version returned 200
 *   `{success:true}` even when Firebase had never initialized, so the webhook
 *   log was green while zero pushes went out and there was no signal anywhere
 *   to notice it by. A push pipeline that cannot fail loudly cannot be
 *   debugged.
 */
import { JWT } from "npm:google-auth-library@9.14.1";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.7";

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

/**
 * One token's outcome. Flat rather than a discriminated union because the
 * counting below filters these repeatedly, and `Array.filter` does not narrow
 * a union — the union version only compiles by accident.
 */
interface SendResult {
  token: string;
  ok: boolean;
  dead: boolean;
  status: number;
  detail: unknown;
}

interface NotificationRecord {
  id: string;
  org_id: string | null;
  audience: string | null;
  title: string;
  body: string | null;
  kind: string | null;
  link?: string | null;
}

/**
 * Reads and validates the service account. Throws rather than returning null —
 * a missing or malformed credential is a deployment fault, and the caller
 * turns it into a 500 so it shows up in the function log and the trigger's
 * response instead of being counted as a delivery.
 */
function loadServiceAccount(): ServiceAccount {
  const raw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
  if (!raw) {
    throw new Error(
      "FIREBASE_SERVICE_ACCOUNT is not set. " +
        "Run: supabase secrets set FIREBASE_SERVICE_ACCOUNT='<service account json>'",
    );
  }

  let parsed: Partial<ServiceAccount>;
  try {
    parsed = JSON.parse(raw);
  } catch {
    // Shape only, never content: enough to tell a truncated value from one
    // wrapped in an extra pair of quotes from one that never got past the
    // shell, without putting any of the credential in a log line.
    throw new Error(
      "FIREBASE_SERVICE_ACCOUNT is not valid JSON " +
        `(length ${raw.length}, starts ${JSON.stringify(raw.slice(0, 1))}, ` +
        `ends ${JSON.stringify(raw.slice(-1))}). ` +
        'Re-set it with: supabase secrets set ' +
        'FIREBASE_SERVICE_ACCOUNT="$(cat service-account.json)"',
    );
  }

  const missing = (["project_id", "client_email", "private_key"] as const)
    .filter((k) => !parsed[k]);
  if (missing.length > 0) {
    throw new Error(
      `FIREBASE_SERVICE_ACCOUNT is missing: ${missing.join(", ")}`,
    );
  }

  return {
    project_id: parsed.project_id!,
    client_email: parsed.client_email!,
    // Secrets set from a shell almost always carry escaped newlines rather
    // than real ones, and the signer rejects the key without them.
    private_key: parsed.private_key!.replace(/\\n/g, "\n"),
  };
}

// The isolate outlives a single request, so the OAuth token is worth keeping.
// FCM tokens last an hour; 60s of slack covers clock skew and the send itself.
let cachedToken: { value: string; expiresAt: number } | null = null;

async function getAccessToken(account: ServiceAccount): Promise<string> {
  if (cachedToken && Date.now() < cachedToken.expiresAt) {
    return cachedToken.value;
  }

  const jwt = new JWT({
    email: account.client_email,
    key: account.private_key,
    scopes: [FCM_SCOPE],
  });

  const { access_token, expiry_date } = await jwt.authorize();
  if (!access_token) {
    throw new Error("Firebase rejected the service account credentials");
  }

  cachedToken = {
    value: access_token,
    expiresAt: (expiry_date ?? Date.now() + 3_600_000) - 60_000,
  };
  return access_token;
}

/** FCM rejects non-string data values, so everything is stringified up front. */
function buildMessage(record: NotificationRecord, token: string) {
  return {
    message: {
      token,
      notification: {
        title: record.title,
        body: record.body ?? "",
      },
      data: {
        notification_id: record.id,
        kind: record.kind ?? "",
        // Tapping the push opens the screen the notification is about.
        route: record.link ?? "notifications",
      },
      android: {
        // Without this the message is collapsible and deferrable, which in
        // Doze can mean "tomorrow morning" for a stock transfer.
        priority: "HIGH",
        notification: {
          channel_id: "high_importance_channel",
          default_sound: true,
        },
      },
      apns: {
        headers: { "apns-priority": "10" },
        payload: { aps: { sound: "default" } },
      },
    },
  };
}

/**
 * A token FCM reports as gone is gone for good — the app was uninstalled, or
 * the token rotated and this row is the stale half. Leaving it costs a failed
 * request on every future send, so it is dropped on sight.
 *
 * Only UNREGISTERED says that. Two other codes look similar and are not:
 *
 *   SENDER_ID_MISMATCH means the token and the service account belong to
 *   different Firebase projects, which is what a wrong FIREBASE_SERVICE_ACCOUNT
 *   looks like. Treating it as dead once wiped every recipient's token and
 *   still answered 200.
 *
 *   INVALID_ARGUMENT also covers a bad message, such as one over FCM's 4 KB
 *   limit, which would fail for every recipient at once.
 */
const DEAD_TOKEN_CODE = "UNREGISTERED";

function fcmErrorCodes(payload: unknown): string[] {
  const details =
    (payload as { error?: { details?: Array<{ errorCode?: string }> } })
      ?.error?.details ?? [];
  return details.flatMap((d) => (d.errorCode ? [d.errorCode] : []));
}

function isDeadToken(payload: unknown): boolean {
  return fcmErrorCodes(payload).includes(DEAD_TOKEN_CODE);
}

Deno.serve(async (req) => {
  try {
    const payload = await req.json();
    const posted = payload?.record as NotificationRecord | undefined;

    if (!posted?.id) {
      return json({ error: "No notification record in payload" }, 400);
    }

    // Loaded before any work is done: there is no point resolving an audience
    // for a send that cannot happen.
    const account = loadServiceAccount();

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
    );

    // Only the id is taken from the request. The gateway accepts the public
    // anon key, so anyone could post a made-up record here; reading the row
    // back means a caller can only re-send a notification that really
    // exists, to the audience it was really addressed to, with its real text.
    const { data: stored, error: storedError } = await supabase
      .from("notifications")
      .select("id, org_id, audience, title, body, kind, link")
      .eq("id", posted.id)
      .maybeSingle();
    if (storedError) {
      throw new Error(`Could not load notification: ${storedError.message}`);
    }
    if (!stored) {
      return json({ error: `Notification ${posted.id} not found` }, 404);
    }
    const record = stored as NotificationRecord;
    if (!record.org_id && !record.audience) {
      return json({ error: `Notification ${record.id} targets nobody` }, 400);
    }

    // `org_id` addresses one organization; `audience` broadcasts to a role.
    // The check constraint on the table guarantees exactly one is set.
    const profileQuery = record.org_id
      ? supabase.from("profiles").select("id").eq("org_id", record.org_id)
      : supabase.from("profiles").select("id").eq("role", record.audience!);

    const { data: profiles, error: profileError } = await profileQuery;
    if (profileError) {
      throw new Error(`Could not resolve audience: ${profileError.message}`);
    }

    const userIds = (profiles ?? []).map((p) => p.id);
    if (userIds.length === 0) {
      // Not a fault: an org with no users yet is a normal state.
      return json({ delivered: 0, reason: "no users in audience" });
    }

    const { data: rows, error: tokenError } = await supabase
      .from("fcm_tokens")
      .select("token")
      .in("user_id", userIds);
    if (tokenError) {
      throw new Error(`Could not read fcm_tokens: ${tokenError.message}`);
    }

    const tokens = [...new Set((rows ?? []).map((r) => r.token))];
    if (tokens.length === 0) {
      // Also not a fault, but the common cause of "nobody got it": every user
      // in the audience is signed in somewhere that never registered a token
      // (iOS without APNs configured, or a denied permission prompt).
      return json({ delivered: 0, reason: "no registered devices" });
    }

    const accessToken = await getAccessToken(account);
    const endpoint =
      `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`;

    // HTTP v1 has no multicast — one request per token, all in flight at once.
    const results: SendResult[] = await Promise.all(
      tokens.map(async (token): Promise<SendResult> => {
        const res = await fetch(endpoint, {
          method: "POST",
          headers: {
            Authorization: `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify(buildMessage(record, token)),
        });

        if (res.ok) {
          return {
            token,
            ok: true,
            dead: false,
            status: res.status,
            detail: null,
          };
        }

        const detail = await res.json().catch(() => null);
        return {
          token,
          ok: false,
          dead: isDeadToken(detail),
          status: res.status,
          detail,
        };
      }),
    );

    const failures = results.filter((r) => !r.ok);
    const dead = failures.filter((r) => r.dead).map((r) => r.token);

    if (dead.length > 0) {
      await supabase.from("fcm_tokens").delete().in("token", dead);
    }

    // Logged per token, not just counted: "3 failures" tells you nothing about
    // which project or which device is wrong.
    for (const f of failures) {
      console.error(
        `send-push: ${f.status} for token …${f.token.slice(-8)}`,
        JSON.stringify(f.detail),
      );
    }

    const delivered = results.length - failures.length;
    const mismatched = failures.filter((f) =>
      fcmErrorCodes(f.detail).includes("SENDER_ID_MISMATCH")
    ).length;
    if (mismatched > 0) {
      console.error(
        `send-push: ${mismatched} of ${results.length} tokens do not belong ` +
          `to Firebase project ${account.project_id}; tokens kept.`,
      );
    }
    // The key is only to blame when nothing got through and nothing else
    // explains it; one mismatch beside a delivery is just an old token.
    const wrongKey = delivered === 0 && mismatched > 0 &&
      mismatched === failures.length - dead.length;

    // Every device rejected the message and none of them were merely stale —
    // that is a real outage (bad credentials, wrong project), not a delivery.
    if (delivered === 0 && dead.length < failures.length) {
      return json({
        error: wrongKey
          ? "every send failed: FIREBASE_SERVICE_ACCOUNT is for a different " +
            "Firebase project than the app"
          : "every send failed",
        notification_id: record.id,
        attempted: results.length,
        pruned: dead.length,
        mismatched,
      }, 502);
    }

    return json({
      notification_id: record.id,
      attempted: results.length,
      delivered,
      pruned: dead.length,
      mismatched,
    });
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    console.error("send-push:", message);
    return json({ error: message }, 500);
  }
});

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}
