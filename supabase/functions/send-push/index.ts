import { serve } from "https://deno.land/std@0.192.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.33.1";
import admin from "npm:firebase-admin@11.10.1";

if (!admin.apps.length) {
  const serviceAccountRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
  if (serviceAccountRaw) {
    try {
      admin.initializeApp({
        credential: admin.credential.cert(JSON.parse(serviceAccountRaw)),
      });
    } catch (e) {
      console.error("Failed to initialize Firebase Admin:", e);
    }
  }
}

serve(async (req) => {
  try {
    const payload = await req.json();
    const record = payload.record; // This is the notification row inserted

    if (!record || !record.id) {
      return new Response("No record found", { status: 400 });
    }

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? ""
    );

    let userIds: string[] = [];

    // Determine the audience based on org_id or audience field
    if (record.org_id) {
      const { data: profiles } = await supabase
        .from("profiles")
        .select("id")
        .eq("org_id", record.org_id);
      if (profiles) {
        userIds = profiles.map((p: any) => p.id);
      }
    } else if (record.audience) {
      const { data: profiles } = await supabase
        .from("profiles")
        .select("id")
        .eq("role", record.audience);
      if (profiles) {
        userIds = profiles.map((p: any) => p.id);
      }
    }

    if (userIds.length === 0) {
      return new Response(JSON.stringify({ message: "No users found for this notification" }), {
        headers: { "Content-Type": "application/json" },
        status: 200,
      });
    }

    // Get FCM tokens for these users
    const { data: tokens } = await supabase
      .from("fcm_tokens")
      .select("token")
      .in("user_id", userIds);

    if (!tokens || tokens.length === 0) {
      return new Response(JSON.stringify({ message: "No FCM tokens found" }), {
        headers: { "Content-Type": "application/json" },
        status: 200,
      });
    }

    const registrationTokens = tokens.map((t: any) => t.token);

    const message = {
      notification: {
        title: record.title,
        body: record.body,
      },
      tokens: registrationTokens,
    };

    if (admin.apps.length > 0) {
      const response = await admin.messaging().sendEachForMulticast(message);
      console.log(
        "Successfully sent message:",
        response.successCount,
        "successes,",
        response.failureCount,
        "failures"
      );
    } else {
      console.warn(
        "Firebase Admin not initialized. Ensure FIREBASE_SERVICE_ACCOUNT secret is set."
      );
    }

    return new Response(JSON.stringify({ success: true, targets: registrationTokens.length }), {
      headers: { "Content-Type": "application/json" },
    });
  } catch (err: any) {
    console.error("Error sending push notification", err);
    return new Response(String(err?.message ?? err), { status: 500 });
  }
});
