/**
 * invite-org — onboard an organization and mail it a link to set a password.
 *
 * Nobody's password is ever chosen for them. Creating an org creates a login
 * with *no* password at all; what goes out by mail is a single-use link that
 * opens the app on its set-password screen. A GoTrue user with no password
 * cannot complete `signInWithPassword`, so the account is inert until its owner
 * has chosen one.
 *
 * Three modes, one mailer:
 *
 *   create — the full onboarding: org row + auth user + profile, then the link.
 *            Admin can create a distributor or a dealer; a distributor can
 *            create a dealer.
 *
 *   resend — re-issues the link for an org that already exists, for when the
 *            first one expired or was never received.
 *
 *   update_email — corrects the address of an org whose login has never
 *            been used (no password chosen yet), then mails a fresh link to
 *            the new address. Locked once the owner has signed in, because
 *            from then on the address is their login.
 *
 *   reset  — "forgot password", and the only mode that is not authenticated.
 *            See the uniform-response note on `handleReset`.
 *
 * Two clients, deliberately:
 *
 *   caller — built from the request's own Authorization header. The
 *            `create_organization` RPC goes through this one, so its ADMIN_ONLY
 *            / NOT_ALLOWED checks still see the real caller. This function adds
 *            no new way to create an org you could not create before.
 *
 *   admin  — service role. Touches `auth.admin` and `profiles` only.
 *
 * On the link itself: `generateLink` hands back both an `action_link` (a URL on
 * the GoTrue domain that verifies and then redirects) and a `hashed_token`.
 * Only the second is used. Going through `action_link` would mean GoTrue
 * redirecting to the app, which requires the app's URL to be on the project's
 * redirect allow-list and — because the app runs the PKCE flow — a code
 * verifier that only the client that *started* the flow could hold. An
 * admin-minted link has no such client. Mailing the `hashed_token` directly
 * sidesteps both problems: the app calls `verifyOtp` with it and gets a
 * session, with no browser round-trip and nothing to allow-list.
 */

import { createClient, SupabaseClient } from "jsr:@supabase/supabase-js@2";
import nodemailer from "npm:nodemailer@6.9.13";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const GMAIL_USER = Deno.env.get("GMAIL_USER") ?? "";
const GMAIL_APP_PASSWORD = Deno.env.get("GMAIL_APP_PASSWORD") ?? "";
const APP_NAME = Deno.env.get("INVITE_APP_NAME") ?? "Sai Pumps";

/** Where the mailed link points. Mail clients will not follow a `vedarya://`
 *  link directly, so the button has to be `https`.
 *
 *  INVITE_LINK_PAGE is the hosted "Open the app" page (link-page/index.html):
 *  a tap on it opens the app in every browser. Without it, the open-link
 *  function redirects instead, which works in Chrome but not in browsers such
 *  as Opera that refuse to open an app from a redirect. */
const LINK_BASE = Deno.env.get("INVITE_LINK_PAGE")?.trim() ||
  `${SUPABASE_URL}/functions/v1/open-link`;

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, "Content-Type": "application/json" },
  });
}

function fail(code: string, message: string, status: number): Response {
  return json({ code, message }, status);
}

interface Payload {
  mode?: string;
  type?: string;
  name?: string;
  place?: string;
  mobile?: string;
  email?: string;
  gst?: string | null;
  orgId?: string;
}

/** Matches the client's own check (`AppState.isValidEmail`) — deliberately
 *  permissive; the delivery attempt is the real validation. */
const EMAIL_RE = /^[^@\s]+@[^@\s.]+\.[^@\s]+$/;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") {
    return fail("METHOD_NOT_ALLOWED", "Use POST.", 405);
  }

  let payload: Payload;
  try {
    payload = await req.json();
  } catch {
    return fail("INVALID_INPUT", "Malformed request body.", 400);
  }

  // Defaulting to "create" keeps the original single-purpose call shape working
  // for any client that has not been rebuilt.
  const mode = (payload.mode ?? "create").trim();

  const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  // `reset` is reachable without a session — it is the recovery path for
  // someone who by definition cannot sign in. It branches before any of the
  // role machinery below.
  if (mode === "reset") {
    return await handleReset(admin, payload);
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader) {
    return fail("NOT_AUTHENTICATED", "Sign in and try again.", 401);
  }

  const caller = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: callerRole, error: roleError } = await caller.rpc(
    "app_org_role",
  );
  if (roleError || !callerRole) {
    console.error("app_org_role failed", roleError?.message);
    return fail("NOT_AUTHENTICATED", "Sign in and try again.", 401);
  }

  switch (mode) {
    case "create":
      return await handleCreate(admin, caller, String(callerRole), payload);
    case "resend":
      return await handleResend(admin, caller, String(callerRole), payload);
    case "delete":
      return await handleDelete(admin, caller, payload);
    case "update_email":
      return await handleUpdateEmail(admin, caller, String(callerRole), payload);
    default:
      return fail("INVALID_INPUT", "Unknown mode.", 400);
  }
});

// ---------------------------------------------------------------- create ---

async function handleCreate(
  admin: SupabaseClient,
  caller: SupabaseClient,
  callerRole: string,
  payload: Payload,
): Promise<Response> {
  const type = (payload.type ?? "").trim();
  const name = (payload.name ?? "").trim();
  const place = (payload.place ?? "").trim();
  const mobile = (payload.mobile ?? "").trim();
  const email = (payload.email ?? "").trim().toLowerCase();
  const gst = String(payload.gst ?? "").trim() || null;

  if (type !== "distributor" && type !== "dealer") {
    return fail("INVALID_INPUT", "Unknown organization type.", 400);
  }
  if (!name || !place || !mobile) {
    return fail("INVALID_INPUT", "Name, place and mobile are required.", 400);
  }
  if (!EMAIL_RE.test(email)) {
    return fail("INVALID_INPUT", "That email address is not valid.", 400);
  }

  // 1. Refuse early if the caller could not create this org anyway. The
  //    authoritative check is still inside create_organization at step 3 — this
  //    one exists so an unauthorized request cannot get as far as minting an
  //    auth user that then has to be cleaned up.
  const allowed = type === "distributor"
    ? callerRole === "admin"
    : callerRole === "admin" || callerRole === "distributor";
  if (!allowed) {
    return fail("NOT_ALLOWED", "Your account is not allowed to do that.", 403);
  }

  // 2. The login, with no password on it. Deliberately before the org row:
  //    `auth.users.email` is the unique index that actually decides whether
  //    this address is free, so letting it be the thing that rejects a
  //    duplicate means a clash costs no rollback at all. There is no way to ask
  //    GoTrue "is this taken?" without paging every user, so the insert *is*
  //    the check.
  //
  //    `email_confirm: true` marks the address usable without a separate
  //    confirmation round-trip; the set-password link is what proves the
  //    recipient actually holds it.
  const { data: created, error: userError } = await admin.auth.admin.createUser({
    email,
    email_confirm: true,
    user_metadata: { full_name: name },
  });

  if (userError || !created?.user) {
    const raw = `${userError?.message ?? ""} ${
      (userError as { code?: string })?.code ?? ""
    }`;
    if (/already|exists|registered/i.test(raw)) {
      return fail(
        "EMAIL_TAKEN",
        "That email already has an account. Use a different address.",
        409,
      );
    }
    console.error("createUser failed", userError?.message);
    return fail("UNAVAILABLE", "Could not create the login account.", 500);
  }

  const userId = created.user.id;
  const rollbackUser = async () => {
    const { error } = await admin.auth.admin.deleteUser(userId);
    if (error) {
      // An auth user with no org holds its address hostage — nothing can be
      // onboarded on it again until someone removes it by hand.
      console.error(`orphaned auth user ${userId}:`, error.message);
    }
  };

  // 3. The org row, as the caller — role rules enforced in Postgres.
  const { data: orgRow, error: orgError } = await caller.rpc(
    "create_organization",
    {
      p_type: type,
      p_name: name,
      p_place: place,
      p_mobile: mobile,
      p_email: email,
      p_gst: gst,
    },
  );

  const org = Array.isArray(orgRow) ? orgRow[0] : orgRow;

  if (orgError || !org?.id) {
    await rollbackUser();
    const raw = `${orgError?.message ?? ""} ${orgError?.details ?? ""}`;
    if (raw.includes("ADMIN_ONLY") || raw.includes("NOT_ALLOWED")) {
      return fail("NOT_ALLOWED", "Your account is not allowed to do that.", 403);
    }
    // A seeded org can hold an address that has no auth user behind it, so the
    // unique index catches what step 2 could not.
    if (raw.includes("organizations_name_idx")) {
      return fail(
        "NAME_TAKEN",
        "Another organization already uses that name. Choose a different one.",
        409,
      );
    }
    if (raw.includes("organizations_email_idx")) {
      return fail(
        "EMAIL_TAKEN",
        "That email is already on another organization.",
        409,
      );
    }
    console.error("create_organization failed", raw);
    return fail("UNAVAILABLE", "Could not create the organization.", 500);
  }

  // 4. The profile row is what every RLS policy resolves through — without it
  //    the account signs in and then sees nothing.
  const { error: profileError } = await admin.from("profiles").insert({
    id: userId,
    org_id: org.id,
    role: type,
    full_name: name,
  });

  if (profileError) {
    await rollbackUser();
    const { error: orgCleanup } = await admin
      .from("organizations")
      .delete()
      .eq("id", org.id);
    if (orgCleanup) {
      console.error(`orphaned organization ${org.id}:`, orgCleanup.message);
    }
    console.error("profile insert failed", profileError.message);
    return fail("UNAVAILABLE", "Could not link the login to the account.", 500);
  }

  // 5. Mail. Past this point the account is real, so a failure here is reported
  //    rather than thrown — the org exists and the link can be re-issued from
  //    the app's own "Resend password link" action.
  const link = await mintLink(admin, email, "invite");
  const delivery = link.url
    ? await sendInviteLink({ email, name, orgId: org.id, url: link.url, isNew: true })
    : { sent: false, note: link.note };

  return json({
    org,
    email,
    emailSent: delivery.sent,
    note: delivery.note,
  });
}

// ---------------------------------------------------------------- resend ---

async function handleResend(
  admin: SupabaseClient,
  caller: SupabaseClient,
  callerRole: string,
  payload: Payload,
): Promise<Response> {
  const orgId = (payload.orgId ?? "").trim();
  if (!orgId) {
    return fail("INVALID_INPUT", "Which organization?", 400);
  }

  // Read through the *caller* client so RLS decides what is visible, and take
  // the address off the row rather than from the request body — otherwise this
  // would be an authenticated "mail a login link to any address I name".
  const { data: org, error: orgError } = await caller
    .from("organizations")
    .select("id, name, email, type, parent_id")
    .eq("id", orgId)
    .maybeSingle();

  if (orgError) {
    console.error("org lookup failed", orgError.message);
    return fail("UNAVAILABLE", "Could not read that organization.", 500);
  }
  if (!org) {
    return fail("NOT_ALLOWED", "Your account is not allowed to do that.", 403);
  }

  // Visibility is not authority: a dealer can see its parent distributor, and a
  // distributor can see the admin org. Re-issuing someone's login link is a
  // management action, so state who may do it rather than inferring it from the
  // select having succeeded.
  let permitted = false;
  if (callerRole === "admin") {
    permitted = true;
  } else if (callerRole === "distributor" && org.type === "dealer") {
    const { data: mine } = await caller.rpc("app_org_id");
    permitted = !!mine && org.parent_id === mine;
  }
  if (!permitted) {
    return fail("NOT_ALLOWED", "Your account is not allowed to do that.", 403);
  }

  const email = String(org.email ?? "").trim().toLowerCase();
  if (!EMAIL_RE.test(email)) {
    return fail(
      "NO_EMAIL",
      "That organization has no email address on it. Add one first.",
      400,
    );
  }

  // "invite" rather than "reset": a resend is nearly always for someone who
  // never got in at all, and there is no way to ask GoTrue whether an account
  // has a password yet. Worst case the screen says "Create your password" to
  // someone replacing one, which is not wrong so much as slightly formal.
  const link = await mintLink(admin, email, "invite");
  if (!link.url) {
    // The commonest cause by far is a seeded org whose address never had an
    // auth user behind it. Saying that is more use than "could not send".
    if (link.missingUser) {
      return fail(
        "NO_ACCOUNT",
        "That organization has no login account behind it yet.",
        409,
      );
    }
    return fail("UNAVAILABLE", link.note ?? "Could not issue a link.", 500);
  }

  const delivery = await sendInviteLink({
    email,
    name: String(org.name ?? ""),
    orgId: String(org.id),
    url: link.url,
    isNew: false,
  });

  return json({ email, emailSent: delivery.sent, note: delivery.note });
}

// ----------------------------------------------------------- update email ---

async function handleUpdateEmail(
  admin: SupabaseClient,
  caller: SupabaseClient,
  callerRole: string,
  payload: Payload,
): Promise<Response> {
  const orgId = (payload.orgId ?? "").trim();
  const email = String(payload.email ?? "").trim().toLowerCase();
  if (!orgId) {
    return fail("INVALID_INPUT", "Which organization?", 400);
  }
  if (!EMAIL_RE.test(email)) {
    return fail("INVALID_INPUT", "Enter a valid email address.", 400);
  }

  // Same authority rule as resend: admin edits anyone, a distributor only its
  // own dealers. Read through the caller so RLS decides visibility first.
  const { data: org, error: orgError } = await caller
    .from("organizations")
    .select("id, name, email, type, parent_id")
    .eq("id", orgId)
    .maybeSingle();
  if (orgError) {
    console.error("org lookup failed", orgError.message);
    return fail("UNAVAILABLE", "Could not read that organization.", 500);
  }
  if (!org) {
    return fail("NOT_ALLOWED", "Your account is not allowed to do that.", 403);
  }
  let permitted = false;
  if (callerRole === "admin") {
    permitted = org.type !== "admin";
  } else if (callerRole === "distributor" && org.type === "dealer") {
    const { data: mine } = await caller.rpc("app_org_id");
    permitted = !!mine && org.parent_id === mine;
  }
  if (!permitted) {
    return fail("NOT_ALLOWED", "Your account is not allowed to do that.", 403);
  }

  if (String(org.email ?? "").toLowerCase() === email) {
    return json({ email, emailSent: false, note: "That is already the address on file." });
  }

  // Taken by another org, or by any login at all?
  // Case-insensitive exact match: `_` and `%` in an address are escaped so
  // they are not read as wildcards.
  const pattern = email.replace(/[\\%_]/g, (c) => `\\${c}`);
  const { data: clashes, error: clashError } = await admin
    .from("organizations")
    .select("id")
    .ilike("email", pattern)
    .neq("id", orgId)
    .limit(1);
  if (clashError) {
    console.error("email clash check failed", clashError.message);
    return fail("UNAVAILABLE", "Could not check that email.", 500);
  }
  if ((clashes ?? []).length > 0) {
    return fail("EMAIL_TAKEN", "That email already has an account. Use a different address.", 409);
  }

  const { data: profile } = await admin
    .from("profiles")
    .select("id")
    .eq("org_id", orgId)
    .limit(1)
    .maybeSingle();

  // The login's address before the change, to put back if saving the
  // organization row fails, so the two never disagree.
  let previousAuthEmail: string | null = null;

  if (profile?.id) {
    const { data: userData, error: userError } = await admin.auth.admin
      .getUserById(profile.id);
    if (userError || !userData?.user) {
      console.error("getUserById failed", userError?.message);
      return fail("UNAVAILABLE", "Could not read that login.", 500);
    }
    // Same signal org_directory uses for "has chosen a password".
    if (userData.user.user_metadata?.password_set === true) {
      return fail(
        "EMAIL_LOCKED",
        "This user has already set a password, so the email can no longer be changed.",
        409,
      );
    }
    previousAuthEmail = userData.user.email ?? null;
    const { error: updateError } = await admin.auth.admin.updateUserById(
      profile.id,
      { email, email_confirm: true },
    );
    if (updateError) {
      const text = updateError.message ?? "";
      if (/already|registered|exists/i.test(text)) {
        return fail("EMAIL_TAKEN", "That email already has an account. Use a different address.", 409);
      }
      console.error("updateUserById failed", text);
      return fail("UNAVAILABLE", "Could not change that login's email.", 500);
    }
  }

  const { error: rowError } = await admin
    .from("organizations")
    .update({ email })
    .eq("id", orgId);
  if (rowError) {
    console.error("organizations email update failed", rowError.message);
    if (profile?.id && previousAuthEmail) {
      const { error: undoError } = await admin.auth.admin.updateUserById(
        profile.id,
        { email: previousAuthEmail, email_confirm: true },
      );
      if (undoError) console.error("auth email rollback failed", undoError.message);
    }
    return fail("UNAVAILABLE", "Could not save the new email.", 500);
  }

  if (!profile?.id) {
    return json({ email, emailSent: false, note: "Saved. This organization has no login yet." });
  }

  // The old link went to the old address; send a fresh one to the new one.
  const link = await mintLink(admin, email, "invite");
  if (!link.url) {
    return json({ email, emailSent: false, note: link.note ?? "Saved, but no link could be issued." });
  }
  const delivery = await sendInviteLink({
    email,
    name: String(org.name ?? ""),
    orgId: String(org.id),
    url: link.url,
    isNew: false,
  });
  return json({ email, emailSent: delivery.sent, note: delivery.note });
}

// ----------------------------------------------------------------- delete ---

/**
 * Deletes an organization *and* the auth user(s) behind it.
 *
 * `delete_organization` is a Postgres function, so it can remove
 * `organizations`, `profiles` and `notifications` rows but has no reach into
 * `auth.users` — that table only the GoTrue admin API can touch, which is why
 * this lives in the edge function rather than being one more RPC. Without this
 * step a deleted org's email stays wedged in `auth.users` forever and
 * `handleCreate` above rejects any attempt to reuse it with EMAIL_TAKEN.
 */
async function handleDelete(
  admin: SupabaseClient,
  caller: SupabaseClient,
  payload: Payload,
): Promise<Response> {
  const orgId = (payload.orgId ?? "").trim();
  if (!orgId) {
    return fail("INVALID_INPUT", "Which organization?", 400);
  }

  // The login(s) behind this org, gathered before delete_organization removes
  // the profiles that name them — afterwards there is no way to find them.
  const { data: profiles, error: profilesError } = await admin
    .from("profiles")
    .select("id")
    .eq("org_id", orgId);

  if (profilesError) {
    console.error("profile lookup failed", profilesError.message);
    return fail("UNAVAILABLE", "Could not read that organization.", 500);
  }

  // Role checks, the emptiness guard, and the org/profile/notification rows
  // all already live in this one Postgres function — run it as the caller so
  // its ADMIN_ONLY / NOT_ALLOWED checks see the real caller, same as create.
  const { error: deleteError } = await caller.rpc("delete_organization", {
    p_id: orgId,
  });

  if (deleteError) {
    const raw = `${deleteError.message ?? ""} ${deleteError.details ?? ""}`;
    if (raw.includes("NOT_ALLOWED")) {
      return fail("NOT_ALLOWED", "Your account is not allowed to do that.", 403);
    }
    if (raw.includes("ORG_NOT_EMPTY")) {
      return fail(
        "ORG_NOT_EMPTY",
        "That organization still has records against it.",
        409,
      );
    }
    console.error("delete_organization failed", raw);
    return fail("UNAVAILABLE", "Could not delete that organization.", 500);
  }

  // The org row is gone; free its login(s) too, or the email stays taken and
  // nothing can be onboarded on it again. Best-effort past this point — the
  // org is already deleted, so a failure here is logged, not thrown.
  for (const profile of profiles ?? []) {
    const { error } = await admin.auth.admin.deleteUser(profile.id);
    if (error) {
      console.error(`orphaned auth user ${profile.id}:`, error.message);
    }
  }

  return json({ ok: true });
}

// ----------------------------------------------------------------- reset ---

/**
 * "Forgot password". Unauthenticated by necessity.
 *
 * The reply is identical whether or not the address exists, whether or not it
 * has an auth user, and whether or not the mail provider accepted the message.
 * That uniformity is the whole defence: anything that varied with the outcome
 * would turn this into an account-enumeration oracle, and it is reachable by
 * anyone holding the anon key — which ships inside the app.
 *
 * It is therefore also an open trigger for outbound mail. There is no per-IP
 * limit available here; the ceiling is whatever the mail provider enforces. If
 * that becomes a problem the fix is a counter keyed by address, not a more
 * talkative response.
 */
async function handleReset(
  admin: SupabaseClient,
  payload: Payload,
): Promise<Response> {
  const uniform = () => json({ ok: true });

  const email = (payload.email ?? "").trim().toLowerCase();
  if (!EMAIL_RE.test(email)) return uniform();

  const link = await mintLink(admin, email, "reset");
  if (!link.url) return uniform();

  await sendInviteLink({ email, name: "", orgId: "", url: link.url, isNew: false });
  return uniform();
}

// ------------------------------------------------------------------ link ---

interface MintedLink {
  url: string | null;
  note: string | null;
  /** True when the address has no auth user — worth distinguishing, because it
   *  is a fixable data problem rather than an outage. */
  missingUser: boolean;
}

/**
 * Mints a single-use set-password link for [email].
 *
 * [flow] rides along in the URL purely so the app can word its heading
 * correctly — "Create your password" for someone who has never had one,
 * "Set a new password" for a reset. It carries no authority and is not checked
 * anywhere: the `hashed_token` is the only thing that grants a session.
 */
async function mintLink(
  admin: SupabaseClient,
  email: string,
  flow: "invite" | "reset",
): Promise<MintedLink> {
  // `recovery` rather than `invite` on purpose: it works for an account that
  // has never had a password *and* for one resetting an existing one, so the
  // invite path and the forgot-password path stay a single code path all the
  // way to the app's set-password screen.
  //
  // No `redirectTo` is passed — see the note at the top of the file. Nothing
  // reads `properties.action_link`.
  const { data, error } = await admin.auth.admin.generateLink({
    type: "recovery",
    email,
  });

  if (error || !data?.properties?.hashed_token) {
    const raw = `${error?.message ?? ""} ${
      (error as { code?: string })?.code ?? ""
    }`;
    const missingUser = /not found|no user|missing/i.test(raw);
    if (!missingUser) console.error("generateLink failed", error?.message);
    return {
      url: null,
      note: "Could not issue a set-password link.",
      missingUser,
    };
  }

  const token = encodeURIComponent(data.properties.hashed_token);
  return {
    url: `${LINK_BASE}?token_hash=${token}&type=recovery&flow=${flow}`,
    note: null,
    missingUser: false,
  };
}

// ------------------------------------------------------------------ mail ---

interface Delivery {
  sent: boolean;
  note: string | null;
}

function escapeHtml(input: string): string {
  return input
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

async function sendInviteLink(args: {
  email: string;
  name: string;
  orgId: string;
  url: string;
  isNew: boolean;
}): Promise<Delivery> {
  if (!GMAIL_USER || !GMAIL_APP_PASSWORD) {
    // Not an error — a project can be stood up before its mail provider is.
    // Saying so plainly stops the app claiming a send that never happened.
    return { sent: false, note: "Email delivery is not configured yet." };
  }

  const greeting = args.name ? `Hello ${args.name},` : "Hello,";
  const opening = args.isNew
    ? `An account has been created for you on ${APP_NAME}.`
    : `Here is a new link to set your ${APP_NAME} password.`;

  const text = [
    greeting,
    ``,
    opening,
    ``,
    ...(args.orgId ? [`  Organization ID: ${args.orgId}`, ``] : []),
    `Open this link on the device with the app installed to choose your`,
    `password:`,
    ``,
    `  ${args.url}`,
    ``,
    `The link works once and expires within the hour. If it has already`,
    `expired, use "Forgot password" on the sign-in screen to get another.`,
    ``,
    `No password has been set for you — you choose your own, and nobody`,
    `else ever sees it.`,
    ``,
    `— ${APP_NAME}`,
  ].join("\n");

  // The link is `https` (see LINK_BASE), so both the button and the
  // plain-text copy are tappable in every mail client.
  const buttonUrl = escapeHtml(args.url);
  const html = [
    `<div style="font-family:-apple-system,Segoe UI,Roboto,sans-serif;`,
    `color:#1a1a1a;line-height:1.5;max-width:480px">`,
    `<p>${escapeHtml(greeting)}</p>`,
    `<p>${escapeHtml(opening)}</p>`,
    ...(args.orgId
      ? [`<p>Organization ID: <b>${escapeHtml(args.orgId)}</b></p>`]
      : []),
    `<p>Open this on the device with the app installed to choose your `,
    `password:</p>`,
    `<p style="margin:24px 0">`,
    `<a href="${buttonUrl}" `,
    `style="display:inline-block;background:#1f6b3a;color:#ffffff;`,
    `text-decoration:none;padding:12px 28px;border-radius:8px;`,
    `font-weight:600">Set your password</a>`,
    `</p>`,
    `<p style="color:#666;font-size:13px">The link works once and expires `,
    `within the hour. If it has already expired, use "Forgot password" on `,
    `the sign-in screen to get another.</p>`,
    `<p style="color:#666;font-size:13px">No password has been set for `,
    `you — you choose your own, and nobody else ever sees it.</p>`,
    `<p>— ${escapeHtml(APP_NAME)}</p>`,
    `</div>`,
  ].join("");

  const subject = args.isNew
    ? `Set your ${APP_NAME} password`
    : `Your new ${APP_NAME} password link`;

  try {
    const transporter = nodemailer.createTransport({
      service: "gmail",
      auth: {
        user: GMAIL_USER,
        pass: GMAIL_APP_PASSWORD.replace(/\s+/g, ""),
      },
    });

    await transporter.sendMail({
      from: `"${APP_NAME}" <${GMAIL_USER}>`,
      to: args.email,
      subject,
      text,
      html,
    });

    return { sent: true, note: null };
  } catch (error) {
    console.error("Gmail SMTP send error:", error instanceof Error ? error.message : error);
    return { sent: false, note: "The mail provider could not send the message via Gmail." };
  }
}
