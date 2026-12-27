# Supabase backend

The app runs **without** any of this — with no Supabase project configured it
uses `InMemoryPumpRepository`, seeded to match `seed.sql` exactly. Follow these
steps only when you want it talking to a real database.

## 1. Create a project

Create a project at [supabase.com](https://supabase.com), then note its
**Project URL** and **publishable (anon) key** from *Project Settings → API*.

## 2. Apply the SQL

Order matters — `policies.sql` depends on functions declared in `schema.sql`,
and `seed.sql` depends on both.

```bash
export SUPABASE_DB_URL='postgresql://postgres:<password>@db.<ref>.supabase.co:5432/postgres'

psql "$SUPABASE_DB_URL" -f supabase/schema.sql
psql "$SUPABASE_DB_URL" -f supabase/policies.sql
psql "$SUPABASE_DB_URL" -f supabase/seed.sql
```

Or paste each file into the SQL editor in the dashboard, in the same order.

`seed.sql` is idempotent: it truncates the app tables and reuses existing demo
auth users, so it is safe to re-run while iterating.

## 3. Run the app against it

### Recommended (.env file)
Create a `.env` file in the project root containing your credentials (you can copy `.env.example` as a template):
```env
SUPABASE_URL=https://<ref>.supabase.co
SUPABASE_PUBLISHABLE_KEY=<publishable key>
```
Then run the app using:
```bash
flutter run --dart-define-from-file=.env
```

### Alternative (Inline command arguments)
```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable key>
```

`SUPABASE_ANON_KEY` is accepted as an alias for the key. Nothing is read from
source control, and if either define is missing the app silently falls back to
the in-memory data — check the console for the `Supabase not configured` line.

## 4. Deploy the onboarding function

Creating a distributor or dealer creates a login for it **with no password** and
emails a single-use link for choosing one. That is three writes — the
`organizations` row, an auth user, and the `profiles` row joining them — and the
middle one needs a service-role key, which must never reach the client. So it
lives in an edge function:

```bash
supabase functions deploy invite-org
```

`SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY` are injected
by the platform. The mail credentials are not — set them yourself using Gmail SMTP:

```bash
supabase secrets set \
  GMAIL_USER="your-email@gmail.com" \
  GMAIL_APP_PASSWORD="abcd efgh ijkl mnop"
```

> **How to get Google App Password**:
> 1. Turn ON 2-Step Verification on your Google Account (`myaccount.google.com/security`).
> 2. Visit `myaccount.google.com/apppasswords`.
> 3. Generate a 16-character app password and set it in `GMAIL_APP_PASSWORD`.

`INVITE_APP_NAME` is optional and defaults to `Sai Pumps`.

The mailed button is an `https` link to the `open-link` function, which
redirects into the app — mail clients such as Gmail will not open a
`vedarya://` link directly. Deploy it without JWT verification, since a
browser opens it with no session:

```bash
supabase functions deploy open-link --no-verify-jwt
```

`INVITE_LINK_SCHEME` (read by `open-link`) is optional and defaults to
`vedarya://auth-callback` — if you change it, change the intent-filter in
`android/app/src/main/AndroidManifest.xml` and `CFBundleURLTypes` in
`ios/Runner/Info.plist` to match, or the link will open nothing.

#### The "Open the app" page (recommended)

`open-link` only redirects, and many Android browsers (Opera, Samsung
Internet, OEM browsers) refuse to open an app from a redirect: the recipient
sees a blank page. They do open it from a tap, so `link-page/index.html` is a
small static page with an **Open the app** button. Supabase will not serve
HTML from a function, so host the page elsewhere:

1. Put `link-page/index.html` on any static host that serves HTML over
   `https` — GitHub Pages, Netlify or Cloudflare Pages all work on their free
   tiers. Note its URL, e.g. `https://example.github.io/set-password/`.
2. Point `invite-org` at it (run outside the project folder if `.env` holds an
   old `SUPABASE_ACCESS_TOKEN`):

   ```bash
   supabase secrets set INVITE_LINK_PAGE=https://example.github.io/set-password/
   ```

Mail sent after that links to the page. Without the secret, mail links to
`open-link` as before. If you change the app's link scheme, change
`APP_LINK` in the page too.

Note what is *not* required: nothing goes in the dashboard's **Redirect URLs**
allow-list. The function mails the link's `hashed_token` rather than GoTrue's
`action_link`, so no browser ever hits `/auth/v1/verify` and no redirect is
involved. That is deliberate — the app runs the PKCE flow, and a link minted by
an administrator has no code verifier on the recipient's device to pair with, so
a redirect-based link could not be completed. The app calls `verifyOTP` with the
token hash instead, which needs no verifier.

**Without those secrets onboarding still works** — the organization and its
login are created — but no mail goes out, and the function says so. The app
surfaces that honestly: the confirmation screen reports the email as undelivered
and points at *Resend password link* on the organization's own record. It does
not claim a send that did not happen.

### No password is ever generated

Nothing derives, stores, or mails a password. `createUser` is called without a
`password` field at all, so until the recipient opens their link and chooses
one, `signInWithPassword` cannot succeed against that account — there is no
credential to guess, intercept from an inbox, or recompute from the
organization's public details.

The function has three modes, all reaching the email template:

| Mode | Caller | What it does |
|---|---|---|
| `create` | admin, or distributor for a dealer | Onboards the org and mails its first link |
| `resend` | admin, or distributor for its own dealers | Re-issues the link, to the address on the record |
| `reset` | anyone | *Forgot password* — mails a link if the address has an account |

`resend` takes an org id, never an address: it reads the email off the row it
just authorized, so it cannot be used to mail a login link somewhere of the
caller's choosing. Visibility is checked separately from authority, because a
dealer can *see* its parent distributor without being allowed to re-issue its
login.

`reset` is unauthenticated by necessity — the caller is someone who cannot sign
in. It answers identically whether or not the address exists, which is the only
thing standing between it and being an account-enumeration oracle. It is also
therefore an open trigger for outbound mail, bounded only by the mail provider's
own limits; if that needs tightening, the fix is a counter keyed by
address, not a more talkative response.

Links are single-use and expire within the hour. A mail scanner that prefetches
URLs can consume one before the recipient clicks it — *Resend password link* is
the remedy.

## 5. Deploy push notifications

Creating a stock transfer or escalating a damaged unit inserts a row into
`notifications`. A trigger on that table (`notifications_push`, in
`schema.sql`) posts the row to the `send-push` edge function, which resolves
the audience to a set of device tokens and calls Firebase Cloud Messaging.

The trigger ships in the schema rather than being clicked together in the
dashboard, so a freshly applied project either has working push or says why it
does not. Nothing here is required — with the secrets below unset the trigger
returns immediately and the app works exactly as before.

### Deploy the function

```bash
supabase functions deploy send-push
supabase secrets set FIREBASE_SERVICE_ACCOUNT="$(cat path/to/service-account.json)"
```

The service account comes from the Firebase console under *Project settings →
Service accounts → Generate new private key*. It must belong to the same
Firebase project as `android/app/google-services.json`
(`vedarya-221a8`) — a key from a different project authenticates fine and then
rejects every token with `SENDER_ID_MISMATCH`.

`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are injected by the platform.

### Tell the database where to post

The trigger needs the project URL and a service-role key, and neither can live
in source control. They go in [Vault](https://supabase.com/docs/guides/database/vault),
which is encrypted at rest and — unlike a custom `app.settings.*` GUC — is not
reachable through PostgREST:

```sql
select vault.create_secret('https://<ref>.supabase.co', 'project_url');
select vault.create_secret('<service-role-key>',        'service_role_key');
```

Both names are exact; the trigger looks them up by name. Re-run
`schema.sql` afterwards only if you applied it before adding this section —
the secrets are read per-insert, so they can be set at any time.

That is the whole setup. **Do not also create a Database Webhook** on
`notifications` — the trigger and a webhook would each fan every notification
out, and every device would buzz twice.

### Checking it works

The function is deliberately loud. Anything that means *nothing was delivered*
comes back non-2xx, because the previous version returned `200 {success:true}`
even when Firebase had never initialized, which made a completely dead pipeline
indistinguishable from a working one.

```bash
supabase functions logs send-push
```

| Response | Meaning |
|---|---|
| `{delivered: n, pruned: m, mismatched: k}` | Sent. `pruned` counts tokens FCM reported as dead, which are deleted. `mismatched` counts tokens from another Firebase project, which are kept |
| `{delivered: 0, reason: "no registered devices"}` | Nobody in the audience has a row in `fcm_tokens` |
| `{delivered: 0, reason: "no users in audience"}` | The org has no profiles |
| `500 FIREBASE_SERVICE_ACCOUNT …` | The secret is unset or malformed |
| `502 every send failed` | Credentials authenticate but FCM rejects the sends — usually the wrong Firebase project, which the message then says. No token is deleted for that |

`net.http_post` is asynchronous, so a failing call shows up in pg_net's own
table rather than in the statement that caused it:

```sql
select r.status_code, r.content, r.created
  from net._http_response r
 order by r.created desc
 limit 10;
```

To separate a client problem from a server one, take a token straight from the
table and push to it from the Firebase console (*Messaging → Send test
message*). If that arrives, everything on the device is fine:

```sql
select user_id, right(token, 12) as token_tail, updated_at from fcm_tokens;
```

An empty `fcm_tokens` means no device ever registered — on iOS that is expected
until APNs is configured (see below).

### One more step for iOS

The Xcode side is in the repository — `Runner.entitlements` with
`aps-environment`, `CODE_SIGN_ENTITLEMENTS` on all three build configurations,
and the `remote-notification` background mode. What cannot be committed is the
APNs key, so do this once:

1. In the [Apple Developer portal](https://developer.apple.com/account/resources/authkeys/list),
   create an **APNs Auth Key** (`.p8`). Note the Key ID and your Team ID.
2. In the Firebase console, under *Project settings → Cloud Messaging → Apple
   app configuration*, upload the `.p8` with those two IDs.

Until that key is uploaded, `getToken()` returns null on iOS, no row reaches
`fcm_tokens`, and `send-push` reports `no registered devices` — Android is
unaffected and keeps working throughout.

`aps-environment` is committed as `development`, which is right for debug and
TestFlight; automatic signing rewrites it to `production` for an App Store
build, so it does not need changing.

### One device, one owner

`fcm_tokens` is keyed on `(user_id, token)`, so one person can be signed in on
a phone and a tablet and both receive. A *token*, though, is unique across the
table: it identifies an app install, and only whoever is signed in there now
should own it.

That is enforced in two places. `register_fcm_token` deletes the token from any
other user before claiming it, and signing out calls `unregister_fcm_token`
first — before the session is torn down, since the server matches on
`auth.uid()`. Without both, signing out and signing back in as someone else
left the previous user's row pointing at the same handset, and that
organization's notifications kept arriving on it.

## Demo accounts

All use password `pump1234`, matching the three demo buttons on the sign-in
screen:

| Email | Org | Role |
|---|---|---|
| `admin@pumpco.in` | ADM-001 Sai Pumps Manufacturing | admin |
| `distributor@krishnaagri.in` | DST-014 Krishna Agri Distributors | distributor |
| `dealer@saipump.in` | DLR-108 Sai Pump Center | dealer |

## What the schema enforces

The point of moving this off mock data is that the rules stop being suggestions:

- **A pump can only be sold once.** `sales.serial` is `UNIQUE`, and `sell_pump()`
  locks the row with `SELECT … FOR UPDATE` before writing. Two dealers scanning
  the same serial cannot both succeed — the second gets `ALREADY_SOLD`.
- **A distributor or dealer can only move stock it holds.** `create_transfer()`
  counts the serials in the requested range that the caller owns and are
  `in_stock`; anything less than the full range is `RANGE_NOT_OWNED`. There
  is no separate party who needs to accept delivery — ownership moves and
  the transfer is recorded already `delivered` in the same step, for every
  role. **Admin is exempt** from the ownership check only — as the
  manufacturer/warehouse of record, any serial in the range that is missing
  or held elsewhere as `in_stock` is pulled in before the transfer is
  recorded, so admin can send any range with no ownership check and no size
  limit. Serials already `sold`, `returned` or `replaced` are left alone
  regardless of role, since that status tracks a farmer's warranty rather
  than a stock count.
- **A warranty follows the farmer, not the hardware.** `replace_unit()`
  repoints the existing sale row at the new serial, keeping the original
  `sold_on` and `warranty_end`, and leaves the faulty unit with the dealer as
  `replaced`.
- **Only Admin resolves an escalation.** `resolve_return()` refuses any other
  role, and a unit cannot be escalated twice while one is still pending.
- **Roles only see their slice of the network.** RLS on every table routes
  through `app_can_see_org()`: admin sees everything, a distributor sees itself,
  its dealers, and its own parent; a dealer sees itself and its own parent. The
  parent visibility exists so an incoming transfer's sender name resolves for
  the recipient instead of falling back to their code.
- **The sensitive tables are not directly writable.** There is deliberately no
  `INSERT` policy on `sales`; the `SECURITY DEFINER` functions are the only
  writers, and they take the acting organization from the caller's own profile
  rather than from the request.

## Files

| File | Contents |
|---|---|
| `schema.sql` | Tables, enums, indexes, sequences, and the functions: `sell_pump`, `create_transfer`, `replace_unit`, `raise_return`, `resolve_return`, `create_organization`, `stock_ranges`, `org_directory`, `dashboard_metrics`, `sales_by_month`, `serial_history`, `register_fcm_token`. Also the `notifications_push` trigger that hands a new notification to `send-push` |
| `policies.sql` | Row level security, plus function grants |
| `seed.sql` | Organizations, demo auth users, 1,090 serials, transfers, twelve sales, swapped-out units, escalations and notifications |
| `functions/invite-org/` | Edge function: creates an organization, its auth user and its profile together, then emails a single-use link for setting a password. Also serves *resend* and *forgot password* |
| `functions/send-push/` | Edge function: resolves a notification's audience to device tokens and delivers it over the FCM HTTP v1 API, pruning tokens Firebase reports as dead |

Re-applying `schema.sql` over an existing database is safe, but note two
statements that are not `if not exists`: `org_directory` and
`create_organization` are **dropped and recreated**, because both changed
signature when `email` was added and Postgres will not replace a function whose
argument or OUT list moved. Their grants go with them, which is why
`policies.sql` has to run afterwards — the order in step 2 is not optional.

Seeded sales come in two sets: fixed July dates matching the designs, and a
handful anchored inside the *current* month so the dashboards and the reports
chart are never empty regardless of when the seed is applied.

## Applied

These files have now been applied to a live Supabase project (Postgres 17.6)
and verified: all 8 tables, 15 functions, RLS on every table and 17 policies,
with sign-in, RLS scoping and every RPC exercised for all three demo roles.

One thing did shake out on first apply. `auth.users` has four token columns
with no database default — `confirmation_token`, `recovery_token`,
`email_change` and `email_change_token_new` — and GoTrue scans them into Go
strings, so a `NULL` fails the scan for the entire row. Seeded users could not
sign in: `/auth/v1/token` returned `500 Database error querying schema`, while
an unknown email still returned a clean `400`. The insert above now writes `''`
into all eight, and the re-run branch repairs rows written before that.
