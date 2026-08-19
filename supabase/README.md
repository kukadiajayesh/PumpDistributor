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

`INVITE_APP_NAME` is optional and defaults to `Sai Pumps`. `INVITE_LINK_SCHEME`
is optional too and defaults to `vedarya://auth-callback` — if you change
it, change the intent-filter in `android/app/src/main/AndroidManifest.xml` and
`CFBundleURLTypes` in `ios/Runner/Info.plist` to match, or the mailed link will
open nothing.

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

## 5. Deploy Push Notifications

Push notifications use Firebase Cloud Messaging. When a stock transfer is created or an escalation is raised, the database inserts a notification record. An Edge Function (`send-push`) listens for these inserts via a Database Webhook and sends the push notification.

### Deploy the Edge Function
First, deploy the edge function to your project:
```bash
supabase functions deploy send-push
```

Then, set your Firebase Service Account JSON as a Supabase Secret so the function can authenticate with Firebase:
```bash
supabase secrets set FIREBASE_SERVICE_ACCOUNT='{ "type": "service_account", "project_id": "...", ... }'
```

### Create the Database Webhook
In your Supabase Dashboard:
1. Go to **Database → Webhooks**.
2. Click **Create a new Webhook**.
3. **Name**: `on_notification_created`
4. **Table**: `notifications`
5. **Events**: `Insert`
6. **Type**: `Supabase Edge Function`
7. **Edge Function**: select `send-push`
8. **Method**: `POST`
9. Click **Create webhook**.

Real-time push notifications are now active.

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
| `schema.sql` | Tables, enums, indexes, sequences, and the functions: `sell_pump`, `create_transfer`, `replace_unit`, `raise_return`, `resolve_return`, `create_organization`, `stock_ranges`, `org_directory`, `dashboard_metrics`, `sales_by_month`, `serial_history` |
| `policies.sql` | Row level security, plus function grants |
| `seed.sql` | Organizations, demo auth users, 1,090 serials, transfers, twelve sales, swapped-out units, escalations and notifications |
| `functions/invite-org/` | Edge function: creates an organization, its auth user and its profile together, then emails a single-use link for setting a password. Also serves *resend* and *forgot password* |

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
