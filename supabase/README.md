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
- **You can only move stock you hold.** `create_transfer()` counts the serials
  in the requested range that the caller owns and are `in_stock`; anything less
  than the full range is `RANGE_NOT_OWNED`. Ownership itself only changes when
  the receiver calls `confirm_transfer()`.
- **A warranty follows the farmer, not the hardware.** `replace_unit()`
  repoints the existing sale row at the new serial, keeping the original
  `sold_on` and `warranty_end`, and leaves the faulty unit with the dealer as
  `replaced`.
- **Only Admin resolves an escalation.** `resolve_return()` refuses any other
  role, and a unit cannot be escalated twice while one is still pending.
- **Roles only see their slice of the network.** RLS on every table routes
  through `app_can_see_org()`: admin sees everything, a distributor sees itself
  and its dealers, a dealer sees only itself.
- **The sensitive tables are not directly writable.** There is deliberately no
  `INSERT` policy on `sales`; the `SECURITY DEFINER` functions are the only
  writers, and they take the acting organization from the caller's own profile
  rather than from the request.

## Files

| File | Contents |
|---|---|
| `schema.sql` | Tables, enums, indexes, sequences, and the functions: `sell_pump`, `create_transfer`, `confirm_transfer`, `replace_unit`, `raise_return`, `resolve_return`, `create_organization`, `stock_ranges`, `org_directory`, `dashboard_metrics`, `sales_by_month`, `serial_history` |
| `policies.sql` | Row level security, plus function grants |
| `seed.sql` | Organizations, demo auth users, 1,090 serials, transfers, twelve sales, swapped-out units, escalations and notifications |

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
