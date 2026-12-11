/**
 * open-link — the https front door for the set-password links that
 * invite-org mails.
 *
 * The app opens on `vedarya://auth-callback?token_hash=…`, but mail clients
 * (Gmail above all) will not follow a link that is not `http(s)`: the
 * "Set your password" button simply did nothing. So the mail points here
 * instead, and this function redirects the browser into the app.
 *
 * It holds no secret and grants nothing. The `token_hash` is only passed
 * through; the app spends it with `verifyOtp`. A mail scanner that pre-fetches
 * this URL gets a redirect it cannot follow, and the token stays unused.
 *
 * Deploy with `--no-verify-jwt`: the request comes from a browser that has no
 * Supabase session.
 */

/** Must match the scheme/host registered in AndroidManifest.xml and
 *  Info.plist. Same variable invite-org used to read. */
const APP_LINK = Deno.env.get("INVITE_LINK_SCHEME") ??
  "vedarya://auth-callback";

/** Only the parameters the app reads, each checked to its expected shape, so
 *  this cannot be used to bounce anything else into the app. */
const ALLOWED: Record<string, RegExp> = {
  token_hash: /^[A-Za-z0-9_-]{1,256}$/,
  type: /^recovery$/,
  flow: /^(invite|reset)$/,
};

Deno.serve((req) => {
  const url = new URL(req.url);
  const query = new URLSearchParams();
  for (const [key, pattern] of Object.entries(ALLOWED)) {
    const value = url.searchParams.get(key);
    if (value !== null && pattern.test(value)) query.set(key, value);
  }
  if (!query.has("token_hash")) {
    return new Response("This link is incomplete or has been altered.", {
      status: 400,
      headers: { "Content-Type": "text/plain; charset=utf-8" },
    });
  }

  const target = `${APP_LINK}?${query}`;
  // Chrome on Android hands `intent://` URLs to the app reliably, including
  // at the end of a redirect; a bare custom scheme is often ignored there.
  // Other Android browsers (Opera, Samsung, OEM browsers) report "Chrome/" in
  // their user agent too but ignore `intent://` on a redirect, so they get
  // the plain scheme instead.
  const ua = req.headers.get("user-agent") ?? "";
  const isChrome = /Android/i.test(ua) && /Chrome\//.test(ua) &&
    !/OPR\/|OPT\/|Opera|SamsungBrowser|HeyTap|EdgA|Firefox|UCBrowser|MiuiBrowser|YaBrowser|; wv\)/i
      .test(ua);
  const [scheme, rest] = target.split("://");
  const location = isChrome
    ? `intent://${rest}#Intent;scheme=${scheme};end`
    : target;

  return new Response(null, {
    status: 302,
    headers: { Location: location, "Cache-Control": "no-store" },
  });
});
