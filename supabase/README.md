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
- **A dealer can only sell stock it holds.** `sell_pump()` resolves the seller
  from the caller's own profile, so the org id is never taken from the client.
- **Roles only see their slice of the network.** RLS on every table routes
  through `app_can_see_org()`: admin sees everything, a distributor sees itself
  and its dealers, a dealer sees only itself.
- **Sales are not directly writable.** There is deliberately no `INSERT` policy
  on `sales`; the `SECURITY DEFINER` function is the only writer.

## Files

| File | Contents |
|---|---|
| `schema.sql` | Tables, enums, indexes, and the `sell_pump` / `confirm_transfer` / `stock_ranges` / `serial_history` functions |
| `policies.sql` | Row level security, plus function grants |
| `seed.sql` | Organizations, demo auth users, 1,090 serials, transfers, six historic sales, returns and notifications |

## Caveat

These SQL files have **not been executed** against a live Postgres — there was
no local Postgres or Docker available in the environment they were written in.
They are written against the documented Supabase schema conventions, but expect
to fix a typo or two on first apply.
