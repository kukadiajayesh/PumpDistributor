-- =============================================================================
-- Pump Warranty App — schema
-- =============================================================================
-- Apply with:  psql "$SUPABASE_DB_URL" -f supabase/schema.sql
-- then         psql "$SUPABASE_DB_URL" -f supabase/policies.sql
-- then         psql "$SUPABASE_DB_URL" -f supabase/seed.sql
--
-- Model: pumps are individually serialised (8 digits) and move down a chain
--   Admin (manufacturer) -> Distributor -> Dealer -> Farmer
-- Stock is *moved in ranges* but *owned per serial*, so `transfers` records the
-- range the humans think in, while `pumps.owner_org_id` is the truth used for
-- every ownership check. A sale is the terminal event for a serial, which is
-- why `sales.serial` is UNIQUE — that single constraint is what makes
-- double-selling a pump impossible, rather than a UI check that can be raced.
-- =============================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------- enums ----
do $$ begin
  create type org_type        as enum ('admin', 'distributor', 'dealer');
exception when duplicate_object then null; end $$;

do $$ begin
  create type pump_status     as enum ('in_stock', 'sold', 'returned', 'replaced');
exception when duplicate_object then null; end $$;

do $$ begin
  create type transfer_status as enum ('created', 'shipped', 'delivered');
exception when duplicate_object then null; end $$;

do $$ begin
  create type return_status   as enum ('pending', 'accepted', 'rejected');
exception when duplicate_object then null; end $$;

-- -------------------------------------------------------- organizations ----
-- Ids are the human-facing codes the UI already shows (ADM-001, DST-014,
-- DLR-108) rather than surrogate uuids, so screens and support calls speak the
-- same language. `parent_id` gives the one-level hierarchy: dealer -> its
-- distributor -> admin.
create table if not exists organizations (
  id          text primary key,
  type        org_type not null,
  name        text     not null,
  place       text,
  mobile      text,
  email       text,
  gst         text,
  initials    text,
  parent_id   text references organizations (id),
  created_at  timestamptz not null default now()
);

-- `email` post-dates the original table, and the `if not exists` above means
-- editing the body alone would never reach a database that already has the
-- table. Nullable because the rows created before onboarding sent credentials
-- have no address to backfill.
alter table organizations add column if not exists email text;

-- Profile picture: the object path inside the `app-uploads` bucket
-- (`{orgId}/avatars/{file}`). Every login belongs to exactly one organization,
-- and every list in the app shows organizations, so the picture lives here.
alter table organizations add column if not exists avatar_path text;

create index if not exists organizations_parent_idx on organizations (parent_id);
create index if not exists organizations_type_idx   on organizations (type);

-- One organization per address: the email *is* the login, so a second org
-- claiming it would be a second org sharing one account.
create unique index if not exists organizations_email_idx
  on organizations (lower(email)) where email is not null;

-- One organization per name (ignoring case and surrounding space), so two
-- accounts can never be told apart only by their capitalisation. Creating this
-- fails if two organizations already share a name: rename one of them first.
create unique index if not exists organizations_name_idx
  on organizations (lower(btrim(name)));

-- -------------------------------------------------------------- profiles ---
-- Bridges a Supabase auth user to the organization it acts for. Every RLS
-- policy resolves through this table, so it is the single place a user's scope
-- is defined.
create table if not exists profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  org_id      text not null references organizations (id),
  role        org_type not null,
  full_name   text,
  created_at  timestamptz not null default now()
);

create index if not exists profiles_org_idx on profiles (org_id);

-- ----------------------------------------------------------- pump models ---
create table if not exists pump_models (
  code    text primary key,
  label   text not null,
  hp      numeric(4, 2),
  stages  int
);

-- ----------------------------------------------------------------- pumps ---
-- One row per physical pump. `owner_org_id` is the current holder and is the
-- only thing ownership checks consult.
create table if not exists pumps (
  serial           text primary key check (serial ~ '^[0-9]{8}$'),
  model_code       text references pump_models (code),
  batch            text,
  manufactured_on  date,
  owner_org_id     text not null references organizations (id),
  status           pump_status not null default 'in_stock',
  received_on      date,
  -- Transfer this serial arrived on. Plain text here because `transfers` is
  -- declared below; the foreign key is added at the end of this file.
  received_via     text,
  -- Set when this unit was swapped out under warranty: the serial that took
  -- over its cover, and when. Lets a 'replaced' unit still show the warranty
  -- it used to carry, even though the sale row now points elsewhere.
  replaced_by      text,
  replaced_on      date,
  updated_at       timestamptz not null default now()
);

-- The hot path: "what is in this dealer's stock right now".
create index if not exists pumps_owner_status_idx on pumps (owner_org_id, status, serial);

-- ------------------------------------------------------------- transfers ---
create table if not exists transfers (
  id            text primary key,
  from_org_id   text not null references organizations (id),
  to_org_id     text not null references organizations (id),
  serial_start  text not null check (serial_start ~ '^[0-9]{8}$'),
  serial_end    text not null check (serial_end   ~ '^[0-9]{8}$'),
  qty           int  not null check (qty > 0),
  status        transfer_status not null default 'created',
  created_at    timestamptz not null default now(),
  shipped_at    timestamptz,
  delivered_at  timestamptz,
  constraint transfers_range_ordered check (serial_end >= serial_start)
);

create index if not exists transfers_to_idx   on transfers (to_org_id, status);
create index if not exists transfers_from_idx on transfers (from_org_id, created_at desc);

-- Invoice photo, optional. Post-dates the original table (same reasoning as
-- organizations.email above): nullable, added via `if not exists` so it
-- reaches a database that already has the table.
alter table transfers add column if not exists invoice_path text;
alter table transfers add column if not exists invoice_meta text;

-- Bucket for transfer invoice photos. Private — access is governed entirely
-- by the storage.objects policies in policies.sql, not by bucket visibility.
insert into storage.buckets (id, name, public)
values ('transfer-invoices', 'transfer-invoices', false)
on conflict (id) do nothing;

-- ----------------------------------------------------------------- sales ---
-- `serial` is UNIQUE: one pump can only ever be sold once. This is the
-- invariant the prototype faked with an in-memory check.
create table if not exists sales (
  id               uuid primary key default gen_random_uuid(),
  serial           text not null unique references pumps (serial),
  dealer_org_id    text not null references organizations (id),
  farmer_name      text not null check (length(trim(farmer_name)) > 0),
  farmer_mobile    text not null,
  sold_on          date not null default current_date,
  warranty_months  int  not null check (warranty_months in (3, 6, 9, 12)),
  warranty_end     date not null,
  invoice_path     text,
  invoice_meta     text,
  created_by       uuid references auth.users (id),
  created_at       timestamptz not null default now()
);

create index if not exists sales_dealer_idx  on sales (dealer_org_id, sold_on desc);
create index if not exists sales_expiry_idx  on sales (warranty_end);
create index if not exists sales_mobile_idx  on sales (farmer_mobile);

-- --------------------------------------------------------------- returns ---
create table if not exists returns (
  id                  text primary key,
  serial              text not null references pumps (serial),
  dealer_org_id       text not null references organizations (id),
  reason              text not null,
  status              return_status not null default 'pending',
  replacement_serial  text references pumps (serial),
  evidence_path       text,
  created_at          timestamptz not null default now(),
  resolved_at         timestamptz
);

create index if not exists returns_status_idx on returns (status, created_at desc);
create index if not exists returns_dealer_idx on returns (dealer_org_id);

-- --------------------------------------------------------- notifications ---
-- Either addressed to one org (`org_id`) or broadcast to a whole role
-- (`audience`), matching the admin/dealer notification lists in the UI.
create table if not exists notifications (
  id          uuid primary key default gen_random_uuid(),
  org_id      text references organizations (id),
  audience    org_type,
  title       text not null,
  body        text,
  kind        text,
  created_at  timestamptz not null default now(),
  read_at     timestamptz,
  constraint notifications_target check (org_id is not null or audience is not null)
);

create index if not exists notifications_org_idx on notifications (org_id, created_at desc);

-- Where tapping the notification should take the user: a role-neutral key
-- ('incoming', 'faulty', 'returns', 'sales') the app maps to that role's
-- screen. Null falls back to the notifications list.
alter table notifications add column if not exists link text;

-- =============================================================================
-- Helper functions used by RLS
-- =============================================================================
-- Named app_* rather than current_* to avoid colliding with the reserved
-- `current_role`. SECURITY DEFINER so they can read `profiles` without the
-- policies on `profiles` recursing back into them.

create or replace function app_org_id()
returns text
language sql
stable
security definer
set search_path = public
as $$ select org_id from profiles where id = auth.uid() $$;

create or replace function app_org_role()
returns org_type
language sql
stable
security definer
set search_path = public
as $$ select role from profiles where id = auth.uid() $$;

-- True when the caller may see `target_org`: admin sees everything, a
-- distributor sees itself, its dealers, and its own parent (admin); a dealer
-- sees itself and its own parent (its distributor). The parent visibility is
-- what lets a transfer's "from" org name resolve for the recipient — without
-- it, an incoming transfer from a parent org can only ever show its code.
create or replace function app_can_see_org(target_org text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select case app_org_role()
    when 'admin'       then true
    when 'distributor' then target_org = app_org_id()
                         or exists (select 1 from organizations o
                                     where o.id = target_org
                                       and o.parent_id = app_org_id())
                         or exists (select 1 from organizations o
                                     where o.id = app_org_id()
                                       and o.parent_id = target_org)
    when 'dealer'      then target_org = app_org_id()
                         or exists (select 1 from organizations o
                                     where o.id = app_org_id()
                                       and o.parent_id = target_org)
    else false
  end
$$;

-- =============================================================================
-- sell_pump — the write path for the dealer sell flow
-- =============================================================================
-- Does the ownership check, the already-sold check, the warranty maths and both
-- writes in ONE transaction, so two devices scanning the same serial cannot
-- both succeed. Returns the created sale row.
--
-- Raises (message text is surfaced to the user by SupabasePumpRepository):
--   NOT_IN_STOCK  — serial unknown, not owned by caller, or not sellable
--   ALREADY_SOLD  — a sale already exists for this serial
create or replace function sell_pump(
  p_serial          text,
  p_farmer_name     text,
  p_farmer_mobile   text,
  p_warranty_months int,
  p_invoice_path    text default null,
  p_invoice_meta    text default null
)
returns sales
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org   text := app_org_id();
  v_pump  pumps%rowtype;
  v_sale  sales%rowtype;
begin
  if v_org is null then
    raise exception 'NOT_AUTHENTICATED' using errcode = '28000';
  end if;

  -- Lock the row for the duration of the transaction: the second concurrent
  -- seller blocks here, then fails the status check below.
  select * into v_pump
    from pumps
   where serial = p_serial
     for update;

  if not found or v_pump.owner_org_id <> v_org then
    raise exception 'NOT_IN_STOCK' using errcode = 'P0002';
  end if;

  if v_pump.status = 'sold' or exists (select 1 from sales where serial = p_serial) then
    raise exception 'ALREADY_SOLD' using errcode = '23505';
  end if;

  if v_pump.status <> 'in_stock' then
    raise exception 'NOT_IN_STOCK' using errcode = 'P0002';
  end if;

  insert into sales (serial, dealer_org_id, farmer_name, farmer_mobile,
                     sold_on, warranty_months, warranty_end,
                     invoice_path, invoice_meta, created_by)
  values (p_serial, v_org, trim(p_farmer_name), p_farmer_mobile,
          current_date, p_warranty_months,
          (current_date + make_interval(months => p_warranty_months))::date,
          p_invoice_path, p_invoice_meta, auth.uid())
  returning * into v_sale;

  update pumps
     set status = 'sold', updated_at = now()
   where serial = p_serial;

  return v_sale;
end;
$$;

-- =============================================================================
-- stock_ranges — contiguous blocks of on-hand serials for an organization
-- =============================================================================
-- Collapses individual serials into the ranges the stock screens display. Done
-- server-side with a gaps-and-islands window function so a holder with a
-- hundred thousand serials still returns a handful of rows.
create or replace function stock_ranges(p_org_id text)
returns table (
  range_start    text,
  range_end      text,
  qty            int,
  transfer_id    text,
  received_on    date,
  from_org_name  text
)
language sql
stable
security definer
set search_path = public
as $$
  with held as (
    select
      serial,
      received_via,
      received_on,
      -- Consecutive serials share this value, so it identifies each island.
      serial::bigint - row_number() over (
        partition by received_via order by serial
      ) as island
    from pumps
    where owner_org_id = p_org_id
      and status = 'in_stock'
      -- SECURITY DEFINER skips RLS, so the caller's reach is checked here:
      -- without it any signed-in user could list any org's serials. Same
      -- reach as pumps_read, which already shows an org its parent's stock.
      and app_can_see_org(p_org_id)
  )
  select
    min(held.serial),
    max(held.serial),
    count(*)::int,
    held.received_via,
    max(held.received_on),
    -- Every row in a group shares one transfer, so its sender is constant;
    -- max() just satisfies the aggregate without an extra group-by column.
    max(o.name)
  from held
  left join transfers t on t.id = held.received_via
  left join organizations o on o.id = t.from_org_id
  group by held.island, held.received_via
  order by max(held.received_on) desc nulls last, min(held.serial);
$$;

-- =============================================================================
-- serial_history — chain of custody for the warranty-check / lookup screens
-- =============================================================================
create or replace function serial_history(p_serial text)
returns table (stage text, who text, occurred_on date)
language sql
stable
security definer
set search_path = public
as $$
  -- Postgres won't accept a CASE expression in a UNION query's own ORDER
  -- BY (only plain result-column references) — so the union is wrapped in
  -- a subquery and ranked from the outside instead.
  select h.stage, h.who, h.occurred_on from (
    select 'Manufactured' as stage,
           'Batch ' || coalesce(p.batch, '—') as who,
           p.manufactured_on as occurred_on
      from pumps p where p.serial = p_serial

    union all
    select case o_from.type
             when 'admin' then 'Admin → Distributor'
             else 'Distributor → Dealer'
           end,
           o_to.name || ' · ' || t.id,
           t.delivered_at::date
      from transfers t
      join organizations o_from on o_from.id = t.from_org_id
      join organizations o_to   on o_to.id   = t.to_org_id
     where p_serial between t.serial_start and t.serial_end

    union all
    select 'Sold to farmer',
           s.farmer_name || ' · ' || s.farmer_mobile,
           s.sold_on
      from sales s where s.serial = p_serial
  ) h
  -- Rank by lifecycle stage first, not raw date: a transfer's delivered_at
  -- can be recorded/backfilled after the farmer sale it precedes in reality,
  -- which would otherwise scramble the chain (sale showing before its
  -- transfer). occurred_on only breaks ties within the same stage.
  order by case h.stage
             when 'Manufactured' then 0
             when 'Sold to farmer' then 2
             else 1
           end,
           h.occurred_on nulls last;
$$;

-- =============================================================================
-- Id sequences for records created through the app
-- =============================================================================
-- The human-facing ids (TRF-2267, RTN-0043, DLR-109) continue the series the
-- seed data establishes.
create sequence if not exists transfer_id_seq        start 2267;
create sequence if not exists dealer_transfer_id_seq start 884;
create sequence if not exists return_id_seq          start 43;
create sequence if not exists distributor_id_seq     start 15;
create sequence if not exists dealer_id_seq          start 109;

-- =============================================================================
-- org_directory — organizations of one type, with their counts
-- =============================================================================
-- Backs the distributor and dealer list screens. Counting server-side keeps the
-- client from paging through serials just to show "46 in stock".
--
-- Postgres will not `create or replace` a function whose OUT-parameter list
-- changed, and adding `email` to the returned row is exactly that — hence the
-- drop. The grant in policies.sql goes with the dropped function and is
-- re-issued there.
drop function if exists org_directory(org_type);

create or replace function org_directory(p_type org_type)
returns table (
  id            text,
  type          org_type,
  name          text,
  place         text,
  mobile        text,
  email         text,
  gst           text,
  initials      text,
  parent_id     text,
  stock_count   int,
  sold_count    int,
  dealer_count  int,
  has_password  boolean,
  avatar_path   text,
  has_device    boolean
)
language sql
stable
security definer
set search_path = public
as $$
  select
    o.id, o.type, o.name, o.place, o.mobile, o.email, o.gst, o.initials,
    o.parent_id,
    (select count(*) from pumps p
      where p.owner_org_id = o.id and p.status = 'in_stock')::int,
    -- A dealer's own sales; a distributor's is the sum across its dealers.
    (select count(*) from sales s
      where s.dealer_org_id = o.id
         or (o.type = 'distributor' and s.dealer_org_id in
              (select c.id from organizations c where c.parent_id = o.id)))::int,
    (select count(*) from organizations c where c.parent_id = o.id)::int,
    -- Whether the login behind this org has chosen a password. GoTrue has no
    -- flag for this (see invite-org's handleResend) and the password hash
    -- cannot answer it: GoTrue stores a random hash even for an account
    -- created without a password. Nor can last_sign_in_at — opening the
    -- emailed link signs the person in before they have typed anything. So
    -- the app's set-password step stamps `password_set` into the user's
    -- metadata when the password is actually saved, and that is what this
    -- reads. (Accounts that predate the stamp: see password_set_backfill.sql.)
    coalesce((
      select coalesce(u.raw_user_meta_data ->> 'password_set', '') = 'true'
      from profiles pr
      join auth.users u on u.id = pr.id
      where pr.org_id = o.id
      limit 1
    ), false),
    o.avatar_path,
    -- Whether any phone has registered for push notifications for this org's
    -- login. False means a notification to them goes nowhere.
    exists (
      select 1
      from profiles pr
      join fcm_tokens f on f.user_id = pr.id
      where pr.org_id = o.id
    )
  from organizations o
  where o.type = p_type
    and app_can_see_org(o.id)
  order by o.name;
$$;

-- =============================================================================
-- dashboard_metrics — the headline numbers for whichever role is calling
-- =============================================================================
create or replace function dashboard_metrics()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_org   text     := app_org_id();
  v_role  org_type := app_org_role();
  v_month date     := date_trunc('month', current_date)::date;
  v_prev  date     := (date_trunc('month', current_date) - interval '1 month')::date;
  v_scope text[];
begin
  if v_org is null then
    return '{}'::jsonb;
  end if;

  -- Which dealers' sales count towards this caller's figures.
  v_scope := case v_role
    when 'admin'       then array(select id from organizations where type = 'dealer')
    when 'distributor' then array(select id from organizations where parent_id = v_org)
    else array[v_org]
  end;

  return jsonb_build_object(
    'sales_this_month', (select count(*) from sales
                          where dealer_org_id = any(v_scope) and sold_on >= v_month),
    'sales_last_month', (select count(*) from sales
                          where dealer_org_id = any(v_scope)
                            and sold_on >= v_prev and sold_on < v_month),
    'stock_on_hand',    (select count(*) from pumps
                          where owner_org_id = v_org and status = 'in_stock'),
    'network_stock',    (select count(*) from pumps p
                          where p.status = 'in_stock'
                            and (v_role = 'admin' or p.owner_org_id = any(v_scope))),
    'pending_returns',  (select count(*) from returns r
                          where r.status = 'pending'
                            and (v_role = 'admin' or r.dealer_org_id = any(v_scope))),
    'pending_return_dealers', (select count(distinct r.dealer_org_id) from returns r
                          where r.status = 'pending'
                            and (v_role = 'admin' or r.dealer_org_id = any(v_scope))),
    'oldest_return_days', (select max(extract(day from now() - r.created_at))::int
                          from returns r
                          where r.status = 'pending'
                            and (v_role = 'admin' or r.dealer_org_id = any(v_scope))),
    'dealer_count',     (select count(*) from organizations
                          where type = 'dealer'
                            and (v_role = 'admin' or parent_id = v_org)),
    'distributor_count',(select count(*) from organizations where type = 'distributor'),
    'stock_range_count',(select count(*) from stock_ranges(v_org))
  );
end;
$$;

-- =============================================================================
-- sales_by_month — the reports bar chart
-- =============================================================================
-- Emits one row per calendar month, oldest first, including months with no
-- sales so the chart keeps an even x-axis.
create or replace function sales_by_month(p_months int default 6)
returns table (month text, value int, is_current boolean)
language sql
stable
security definer
set search_path = public
as $$
  with months as (
    select generate_series(
      date_trunc('month', current_date) - make_interval(months => p_months - 1),
      date_trunc('month', current_date),
      interval '1 month'
    ) as bucket
  )
  select
    to_char(m.bucket, 'Mon'),
    (select count(*) from sales s
      where s.sold_on >= m.bucket
        and s.sold_on < m.bucket + interval '1 month'
        -- Same reach as everything else: a dealer counts its own sales, a
        -- distributor its dealers', admin the whole network.
        and app_can_see_org(s.dealer_org_id))::int,
    m.bucket = date_trunc('month', current_date)
  from months m
  order by m.bucket;
$$;

-- =============================================================================
-- create_transfer — send a serial range down the chain
-- =============================================================================
-- Validates that the caller actually owns every serial in the range and that
-- none of them are already sold, then moves ownership and records the
-- movement — both in the same step, for every role. There is no separate
-- party who needs to accept delivery: a transfer is a single already-
-- complete entry, recorded as 'delivered' the moment it's created.
--
-- Admin is the exception on the *ownership check* only: as the
-- manufacturer/warehouse of record, admin is never blocked by who currently
-- holds a serial — any serial in the range that is missing or held
-- elsewhere as 'in_stock' is pulled in before the transfer is recorded,
-- since admin's stock is authoritative, not a count to run out of. Units
-- already 'sold', 'returned' or 'replaced' are left alone regardless of
-- role: that status tracks a farmer's warranty, not a stock limit, and
-- pulling one of those into a transfer would silently un-sell it.
--
-- Raises: RANGE_NOT_OWNED, RANGE_INVALID, NOT_AUTHENTICATED
--
-- Dropped first because the parameter list changed each time (p_mark_shipped
-- went, invoice params arrived) — a function's identity is its name *and*
-- parameter type list, default values aside, so `create or replace` with a
-- different arg count creates a second overload rather than replacing the
-- old one, and a 3-arg call then becomes ambiguous between them.
drop function if exists create_transfer(text, text, text, boolean);
drop function if exists create_transfer(text, text, text);
drop function if exists confirm_transfer(text);

create or replace function create_transfer(
  p_to_org       text,
  p_serial_start text,
  p_serial_end   text,
  -- The invoice photo, if any, is uploaded to storage.objects first (see
  -- transfer-invoices policies) and its path handed in here, since a
  -- transfer row is never revisited after this insert.
  p_invoice_path text default null,
  p_invoice_meta text default null
)
returns transfers
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org      text := app_org_id();
  v_role     org_type := app_org_role();
  v_expected int;
  v_owned    int;
  v_id       text;
  v_transfer transfers%rowtype;
  v_to       organizations%rowtype;
begin
  if v_org is null then
    raise exception 'NOT_AUTHENTICATED' using errcode = '28000';
  end if;
  -- Stock only moves down the chain, to an org directly below the sender —
  -- the same rule create_transfer_batch enforces.
  if v_role not in ('admin', 'distributor') then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;
  select * into v_to from organizations where id = p_to_org;
  if not found
     or (v_role = 'admin' and v_to.type <> 'distributor')
     or (v_role = 'distributor' and (v_to.type <> 'dealer' or v_to.parent_id <> v_org)) then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;

  if p_serial_end < p_serial_start then
    raise exception 'RANGE_INVALID' using errcode = '22023';
  end if;

  v_expected := p_serial_end::bigint - p_serial_start::bigint + 1;

  v_id := case when v_role = 'admin'
            then 'TRF-'   || nextval('transfer_id_seq')
            else 'TRF-D-' || lpad(nextval('dealer_transfer_id_seq')::text, 4, '0')
          end;

  -- Inserted before the pumps write below: pumps.received_via references
  -- transfers(id) (see pumps_received_via_fk), a plain non-deferred FK, so
  -- the row it points at has to exist first or the pumps insert/update
  -- fails constraint validation immediately.
  insert into transfers (id, from_org_id, to_org_id, serial_start, serial_end,
                         qty, status, created_at, shipped_at, delivered_at,
                         invoice_path, invoice_meta)
  values (v_id, v_org, p_to_org, p_serial_start, p_serial_end,
          v_expected, 'delivered', now(), now(), now(),
          p_invoice_path, p_invoice_meta)
  returning * into v_transfer;

  if v_role = 'admin' then
    insert into pumps (serial, owner_org_id, status, manufactured_on,
                       received_on, received_via)
    select lpad(n::text, 8, '0'), p_to_org, 'in_stock', current_date,
           current_date, v_id
      from generate_series(p_serial_start::bigint, p_serial_end::bigint) as n
    on conflict (serial) do update
      set owner_org_id = p_to_org,
          status        = 'in_stock',
          received_on   = current_date,
          received_via  = v_id,
          updated_at    = now()
      where pumps.status = 'in_stock';
  else
    -- Locked first, so a sale or another transfer of the same serials
    -- waits for this one instead of slipping in between count and move.
    perform 1
      from pumps
     where serial between p_serial_start and p_serial_end
       and owner_org_id = v_org
       for update;

    select count(*) into v_owned
      from pumps
     where serial between p_serial_start and p_serial_end
       and owner_org_id = v_org
       and status = 'in_stock';

    if v_owned <> v_expected then
      raise exception 'RANGE_NOT_OWNED' using errcode = 'P0002';
    end if;

    update pumps
       set owner_org_id = p_to_org,
           received_on  = current_date,
           received_via = v_id,
           updated_at   = now()
     where serial between p_serial_start and p_serial_end
       and owner_org_id = v_org
       and status = 'in_stock';
  end if;

  insert into notifications (org_id, title, body, kind, link)
  values (
    p_to_org,
    'Stock received',
    v_expected || ' units · ' || p_serial_start || ' – ' || p_serial_end || ' from ' || (select name from organizations where id = v_org) || '.',
    'green',
    'incoming'
  );

  return v_transfer;
end;
$$;

-- =============================================================================
-- replace_unit — swap a faulty pump for one from the dealer's own stock
-- =============================================================================
-- The warranty follows the farmer, not the hardware: the existing sale row is
-- repointed at the new serial, keeping the original sold_on and warranty_end.
-- The faulty unit stays with the dealer as 'replaced', which is what the
-- escalation screen lists as "damaged units held by you".
--
-- Raises: NOT_SOLD_BY_YOU, REPLACEMENT_NOT_IN_STOCK
create or replace function replace_unit(
  p_damaged_serial     text,
  p_replacement_serial text
)
returns sales
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org  text := app_org_id();
  v_sale sales%rowtype;
begin
  select * into v_sale
    from sales
   where serial = p_damaged_serial
     and dealer_org_id = v_org
     for update;

  if not found then
    raise exception 'NOT_SOLD_BY_YOU' using errcode = 'P0002';
  end if;

  if not exists (
    select 1 from pumps
     where serial = p_replacement_serial
       and owner_org_id = v_org
       and status = 'in_stock'
  ) then
    raise exception 'REPLACEMENT_NOT_IN_STOCK' using errcode = 'P0002';
  end if;

  update pumps
     set status      = 'replaced',
         replaced_by = p_replacement_serial,
         replaced_on = current_date,
         updated_at  = now()
   where serial = p_damaged_serial;

  update pumps set status = 'sold', updated_at = now()
   where serial = p_replacement_serial;

  update sales
     set serial = p_replacement_serial
   where id = v_sale.id
  returning * into v_sale;

  return v_sale;
end;
$$;

-- =============================================================================
-- raise_return — dealer escalates a damaged unit to Admin
-- =============================================================================
-- Raises: NOT_YOUR_UNIT, ALREADY_ESCALATED
create or replace function raise_return(
  p_serial        text,
  p_reason        text,
  p_evidence_path text default null
)
returns returns
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org    text := app_org_id();
  v_id     text;
  v_return returns%rowtype;
begin
  if not exists (
    select 1 from pumps where serial = p_serial and owner_org_id = v_org
  ) then
    raise exception 'NOT_YOUR_UNIT' using errcode = 'P0002';
  end if;

  if exists (
    select 1 from returns where serial = p_serial and status = 'pending'
  ) then
    raise exception 'ALREADY_ESCALATED' using errcode = '23505';
  end if;

  v_id := 'RTN-' || lpad(nextval('return_id_seq')::text, 4, '0');

  insert into returns (id, serial, dealer_org_id, reason, status, evidence_path)
  values (v_id, p_serial, v_org, p_reason, 'pending', p_evidence_path)
  returning * into v_return;

  insert into notifications (audience, title, body, kind)
  values (
    'admin',
    'Damaged unit escalated',
    (select name from organizations where id = v_org) || ' escalated ' || p_serial || ' — ' || p_reason || '.',
    'red'
  );

  return v_return;
end;
$$;

-- =============================================================================
-- resolve_return — Admin accepts or rejects an escalation
-- =============================================================================
create or replace function resolve_return(p_id text, p_accept boolean)
returns returns
language plpgsql
security definer
set search_path = public
as $$
declare
  v_return returns%rowtype;
begin
  if app_org_role() <> 'admin' then
    raise exception 'ADMIN_ONLY' using errcode = '42501';
  end if;

  update returns
     set status      = case when p_accept then 'accepted' else 'rejected' end::return_status,
         resolved_at = now()
   where id = p_id
  returning * into v_return;

  if not found then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;

  return v_return;
end;
$$;

-- =============================================================================
-- create_organization — onboard a distributor (admin) or dealer (distributor)
-- =============================================================================
--
-- Signature change (p_email), so the old five-argument overload has to go or
-- both would resolve and PostgREST would pick one at random. Its grant is
-- re-issued in policies.sql.
drop function if exists create_organization(org_type, text, text, text, text);

create or replace function create_organization(
  p_type   org_type,
  p_name   text,
  p_place  text,
  p_mobile text,
  p_email  text,
  p_gst    text default null
)
returns organizations
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org    text     := app_org_id();
  v_role   org_type := app_org_role();
  v_id     text;
  v_parent text;
  v_result organizations%rowtype;
begin
  -- There is exactly one admin org; nobody creates another through here.
  if p_type not in ('distributor', 'dealer') then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;
  if p_type = 'distributor' and v_role <> 'admin' then
    raise exception 'ADMIN_ONLY' using errcode = '42501';
  end if;
  if p_type = 'dealer' and v_role not in ('admin', 'distributor') then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;

  if p_type = 'distributor' then
    v_id     := 'DST-' || lpad(nextval('distributor_id_seq')::text, 3, '0');
    v_parent := (select id from organizations where type = 'admin' limit 1);
  else
    v_id     := 'DLR-' || lpad(nextval('dealer_id_seq')::text, 3, '0');
    v_parent := v_org;
  end if;

  if p_email is null or position('@' in p_email) = 0 then
    raise exception 'EMAIL_REQUIRED' using errcode = '22023';
  end if;

  insert into organizations (id, type, name, place, mobile, email, gst, parent_id, initials)
  values (
    v_id, p_type, p_name, p_place, p_mobile, lower(trim(p_email)), p_gst, v_parent,
    upper(substr(regexp_replace(p_name, '[^a-zA-Z ]', '', 'g'), 1, 1)) ||
    upper(coalesce(substr(split_part(regexp_replace(p_name, '[^a-zA-Z ]', '', 'g'), ' ', 2), 1, 1), ''))
  )
  returning * into v_result;

  return v_result;
end;
$$;

-- =============================================================================
-- organization_usage — what still points at an organization
-- =============================================================================
-- Drives the delete control: all five counts zero means the row can go. Split
-- by kind so the UI can say *why* a delete is refused rather than just refusing.
--
-- `stock` counts units the org physically holds — in stock, or returned and
-- replaced but not yet cleared. Sold units are counted by `sales_count`, so no
-- unit is counted twice.
create or replace function organization_usage(p_org_id text)
returns table (
  stock_count     int,
  sales_count     int,
  transfer_count  int,
  return_count    int,
  dealer_count    int
)
language sql
stable
security definer
set search_path = public
as $$
  select
    (select count(*) from pumps p
      where p.owner_org_id = p_org_id and p.status <> 'sold')::int,
    (select count(*) from sales s where s.dealer_org_id = p_org_id)::int,
    (select count(*) from transfers t
      where t.from_org_id = p_org_id or t.to_org_id = p_org_id)::int,
    (select count(*) from returns r where r.dealer_org_id = p_org_id)::int,
    (select count(*) from organizations c where c.parent_id = p_org_id)::int
  where app_can_see_org(p_org_id);
$$;

-- =============================================================================
-- delete_organization — remove an organization nothing references
-- =============================================================================
-- Definer rights, so no delete policy is needed on the table: this function is
-- the only way a row leaves `organizations`, and it will not do so while any
-- record still names it. The emptiness check is repeated here rather than
-- trusted from the client's earlier organization_usage call, so a sale landing
-- in between cannot be orphaned.
--
-- Raises:
--   NOT_ALLOWED    — caller is neither admin nor the dealer's own distributor
--   ORG_NOT_EMPTY  — stock, sales, transfers, claims or dealers still exist
create or replace function delete_organization(p_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role   org_type := app_org_role();
  v_org    text     := app_org_id();
  v_parent text;
  v_usage  record;
begin
  select parent_id into v_parent from organizations where id = p_id;
  if not found then
    return;  -- already gone; nothing to do
  end if;

  -- An org may never delete itself, whatever its role: that would strand the
  -- signed-in session's own profile.
  if p_id = v_org then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;
  if v_role <> 'admin' and not (v_role = 'distributor' and v_parent = v_org) then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;

  select * into v_usage from organization_usage(p_id);
  if coalesce(v_usage.stock_count, 0) > 0
     or coalesce(v_usage.sales_count, 0) > 0
     or coalesce(v_usage.transfer_count, 0) > 0
     or coalesce(v_usage.return_count, 0) > 0
     or coalesce(v_usage.dealer_count, 0) > 0 then
    raise exception 'ORG_NOT_EMPTY' using errcode = '23503';
  end if;

  -- Notifications are the one thing allowed to reference a deleted org: they
  -- are transient UI chatter, not part of the audit trail, so they go with it.
  delete from notifications where org_id = p_id;
  delete from profiles      where org_id = p_id;
  delete from organizations where id = p_id;
end;
$$;

-- =============================================================================
-- fcm_tokens — device push tokens for notifications
-- =============================================================================
-- Keyed on the pair, not on `user_id` alone. A person signed in on a phone and
-- a tablet holds two tokens, and the old single-column key silently discarded
-- whichever device registered first.
create table if not exists fcm_tokens (
  user_id     uuid not null references auth.users (id) on delete cascade,
  token       text not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  primary key (user_id, token)
);

-- Widen the key on databases created before that change. `create table if not
-- exists` above leaves an existing table alone, so the repair has to be
-- explicit.
do $$ begin
  if exists (
    select 1
      from pg_constraint
     where conname   = 'fcm_tokens_pkey'
       and conrelid  = 'fcm_tokens'::regclass
       and array_length(conkey, 1) = 1
  ) then
    alter table fcm_tokens drop constraint fcm_tokens_pkey;
    alter table fcm_tokens add primary key (user_id, token);
  end if;
end $$;

-- Any handset that more than one person signed in and out of before the index
-- below existed is holding duplicate rows — that is precisely the bug being
-- fixed, and the leftovers would make the index impossible to create. Keep the
-- most recent claim, which is whoever is actually signed in there now, and
-- drop the rest. The user_id tiebreak only matters for rows written in the
-- same instant, and exists so the outcome is deterministic.
delete from fcm_tokens a
 using fcm_tokens b
 where a.token = b.token
   and (a.updated_at, a.user_id) < (b.updated_at, b.user_id);

-- A token identifies one app install, so exactly one person can hold it: the
-- one currently signed in on that device. Without this, signing out and
-- signing in as someone else left the previous user's row pointing at the same
-- device, and *their* organization's notifications kept arriving on it.
create unique index if not exists fcm_tokens_token_key on fcm_tokens (token);

create or replace function register_fcm_token(p_token text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED' using errcode = '28000';
  end if;

  -- Claim the device from whoever held it last. This is what stops one user's
  -- notifications reaching the next person to sign in on the same handset, and
  -- it is also what keeps the unique index below from rejecting the insert.
  delete from fcm_tokens
   where token = p_token
     and user_id <> v_uid;

  insert into fcm_tokens (user_id, token)
  values (v_uid, p_token)
  on conflict (user_id, token) do update
    set updated_at = now();
end;
$$;

-- Called on sign-out, before the session is torn down — `auth.uid()` is gone
-- afterwards. Scoped to the caller's own rows so that knowing someone else's
-- token is not enough to silence their device.
create or replace function unregister_fcm_token(p_token text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from fcm_tokens
   where token = p_token
     and user_id = auth.uid();
end;
$$;

-- =============================================================================
-- Push delivery — a notifications INSERT calls the send-push edge function
-- =============================================================================
-- This used to be a Database Webhook created by hand in the dashboard, which
-- meant nothing in this repository said whether push was wired up at all: a
-- freshly applied project silently had no webhook, and the only symptom was
-- that nobody's phone buzzed. It is a trigger now, so it applies with the rest
-- of the schema and is as reproducible as every other rule in this file.
--
-- The body deliberately matches the envelope a Database Webhook posts, so
-- `send-push` cannot tell which one invoked it. If you would rather keep the
-- dashboard webhook, drop this trigger — leaving both wired up fans every
-- notification out twice.
--
-- `net.http_post` is asynchronous: it queues the request and returns an id
-- immediately, so a slow or unreachable function can never hold open the
-- transaction that created the transfer. The flip side is that failures land
-- in `net._http_response` rather than in the caller's face — see the query in
-- supabase/README.md for reading them back.

do $$ begin
  create extension if not exists pg_net;
exception when others then
  raise notice 'pg_net unavailable (%); push delivery will be inert', sqlerrm;
end $$;

-- The project URL and service-role key are per-project, so they cannot live in
-- this file. They come out of Supabase Vault, which is encrypted at rest and —
-- unlike a custom GUC such as `app.settings.*` — is not reachable through
-- PostgREST:
--
--   select vault.create_secret('https://<ref>.supabase.co', 'project_url');
--   select vault.create_secret('<service-role-key>',        'service_role_key');
--
create or replace function app_vault_secret(p_name text)
returns text
language plpgsql
security definer
set search_path = public, vault
as $$
declare
  v_value text;
begin
  select decrypted_secret into v_value
    from vault.decrypted_secrets
   where name = p_name
   limit 1;
  return v_value;
exception when others then
  -- Vault is not enabled on this project, or this role cannot read it. Push is
  -- optional, so this reports "not configured" rather than failing the insert.
  return null;
end;
$$;

-- Nothing but the trigger has any business reading secrets back out.
revoke all on function app_vault_secret(text) from public;

create or replace function notify_push()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, net
as $$
declare
  v_url text := app_vault_secret('project_url');
  v_key text := app_vault_secret('service_role_key');
begin
  -- No secrets, or no pg_net, means push was never set up here. That is a
  -- supported state — the app works without it — so the insert goes through
  -- rather than failing a stock transfer over an undelivered notification.
  if v_url is null or v_key is null then
    return null;
  end if;
  -- Checked against pg_proc rather than to_regproc, which also returns null
  -- for an *ambiguous* name — an overload of http_post would otherwise read as
  -- "pg_net is missing" and disable push silently.
  if not exists (
    select 1
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'net'
       and p.proname = 'http_post'
  ) then
    return null;
  end if;

  -- Dynamic so the reference to net.http_post is never resolved on a database
  -- where pg_net is missing and the guard above already returned.
  execute 'select net.http_post(url := $1, headers := $2, body := $3)'
    using
      rtrim(v_url, '/') || '/functions/v1/send-push',
      jsonb_build_object(
        'Content-Type',  'application/json',
        'Authorization', 'Bearer ' || v_key
      ),
      jsonb_build_object(
        'type',       'INSERT',
        'table',      'notifications',
        'schema',     'public',
        'record',     to_jsonb(new),
        'old_record', null
      );

  return null;
end;
$$;

drop trigger if exists notifications_push on notifications;
create trigger notifications_push
  after insert on notifications
  for each row execute function notify_push();

-- =============================================================================
-- Deferred constraints
-- =============================================================================
-- pumps.received_via could not be declared inline because `transfers` is
-- created after `pumps`.
do $$ begin
  alter table pumps
    add constraint pumps_received_via_fk
    foreign key (received_via) references transfers (id);
exception when duplicate_object then null; end $$;

create index if not exists pumps_received_via_idx on pumps (received_via);

-- =============================================================================
-- December 2026 feature set
-- =============================================================================
-- Product types, multi-range sales with a product type per range, the faulty
-- return chain (dealer -> distributor -> admin) with like-for-like
-- replacements sent back on the next sale, farmer state/city, uploads for
-- sale invoices and return photos, and realtime so screens update live.
-- Everything here is additive and safe to re-run.

-- ------------------------------------------------------- product types ----
-- `pump_models` is the product-type catalogue. Admin manages it from the app.
alter table pump_models add column if not exists created_at timestamptz not null default now();

-- ---------------------------------------------------------- transfers -----
-- A sale to a distributor/dealer can carry several serial ranges, each with its
-- own product type. Each range is one `transfers` row; rows from one
-- submission share `batch_id`.
--
-- `is_replacement` marks a range sent to replace faulty units the receiver
-- returned earlier; `replaces_model` is the product type of the faulty units
-- it clears ('' for faulty units that never had a type recorded).
alter table transfers add column if not exists model_code     text references pump_models (code);
alter table transfers add column if not exists batch_id       text;
alter table transfers add column if not exists is_replacement boolean not null default false;
alter table transfers add column if not exists replaces_model text;

create index if not exists transfers_batch_idx on transfers (batch_id);

-- ------------------------------------------------------------ returns -----
-- Faulty units now travel one level up the chain: dealer -> its distributor,
-- distributor -> admin. `from_org_id`/`to_org_id` record that hop;
-- `dealer_org_id` stays as the sender for older readers. Rows created before
-- this change keep a null `to_org_id`, so they never count towards what a
-- sender still owes in replacements.
alter table returns add column if not exists from_org_id text references organizations (id);
alter table returns add column if not exists to_org_id   text references organizations (id);
alter table returns add column if not exists model_code  text;

update returns set from_org_id = dealer_org_id where from_org_id is null;

create index if not exists returns_to_idx on returns (to_org_id, created_at desc);

-- -------------------------------------------------------------- sales -----
alter table sales add column if not exists farmer_state text;
alter table sales add column if not exists farmer_city  text;

-- ------------------------------------------------------------ uploads -----
-- Sale invoice photos and faulty-unit photos. Path is `{orgId}/{kind}/{file}`.
insert into storage.buckets (id, name, public)
values ('app-uploads', 'app-uploads', false)
on conflict (id) do nothing;

-- =============================================================================
-- sell_pump — now also records the farmer's state and city
-- =============================================================================
drop function if exists sell_pump(text, text, text, int, text, text);

create or replace function sell_pump(
  p_serial          text,
  p_farmer_name     text,
  p_farmer_mobile   text,
  p_warranty_months int,
  p_invoice_path    text default null,
  p_invoice_meta    text default null,
  p_farmer_state    text default null,
  p_farmer_city     text default null
)
returns sales
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org   text := app_org_id();
  v_pump  pumps%rowtype;
  v_sale  sales%rowtype;
begin
  if v_org is null then
    raise exception 'NOT_AUTHENTICATED' using errcode = '28000';
  end if;

  -- The invoice photo must be one this org uploaded.
  if p_invoice_path is not null
     and p_invoice_path not like v_org || '/%' then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;

  select * into v_pump
    from pumps
   where serial = p_serial
     for update;

  if not found or v_pump.owner_org_id <> v_org then
    raise exception 'NOT_IN_STOCK' using errcode = 'P0002';
  end if;

  if v_pump.status = 'sold' or exists (select 1 from sales where serial = p_serial) then
    raise exception 'ALREADY_SOLD' using errcode = '23505';
  end if;

  if v_pump.status <> 'in_stock' then
    raise exception 'NOT_IN_STOCK' using errcode = 'P0002';
  end if;

  insert into sales (serial, dealer_org_id, farmer_name, farmer_mobile,
                     sold_on, warranty_months, warranty_end,
                     invoice_path, invoice_meta, created_by,
                     farmer_state, farmer_city)
  values (p_serial, v_org, trim(p_farmer_name), p_farmer_mobile,
          current_date, p_warranty_months,
          (current_date + make_interval(months => p_warranty_months))::date,
          p_invoice_path, p_invoice_meta, auth.uid(),
          nullif(trim(p_farmer_state), ''), nullif(trim(p_farmer_city), ''))
  returning * into v_sale;

  update pumps
     set status = 'sold', updated_at = now()
   where serial = p_serial;

  return v_sale;
end;
$$;

-- =============================================================================
-- create_transfer_batch — one sale, several ranges, a product type per range
-- =============================================================================
-- p_ranges is a JSON array of
--   {"start": "06260001", "end": "06260010", "model_code": "V4-15",
--    "replacement": false, "replaces_model": null}
--
-- Same ownership rules as create_transfer(), applied per range, all in one
-- transaction: if any range fails, nothing is sent. Replacement ranges may not
-- add up to more than the faulty units the receiver has returned to the caller
-- for that product type.
--
-- Raises: NOT_AUTHENTICATED, NOT_ALLOWED, RANGE_INVALID, TYPE_REQUIRED,
--         RANGE_NOT_OWNED, RANGE_TYPE_MISMATCH, REPLACEMENT_TYPE_MISMATCH,
--         REPLACEMENT_EXCEEDS_OWED
create or replace function create_transfer_batch(
  p_to_org       text,
  p_ranges       jsonb,
  p_invoice_path text default null,
  p_invoice_meta text default null
)
returns setof transfers
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org        text     := app_org_id();
  v_role       org_type := app_org_role();
  v_to         organizations%rowtype;
  v_item       jsonb;
  v_start      text;
  v_end        text;
  v_model      text;
  v_repl       boolean;
  v_replaces   text;
  v_expected   int;
  v_owned      int;
  v_mismatch   int;
  v_id         text;
  v_batch      text := 'B-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12);
  v_transfer   transfers%rowtype;
  v_total      int := 0;
  v_ranges     int := 0;
  v_repl_total int := 0;
begin
  if v_org is null then
    raise exception 'NOT_AUTHENTICATED' using errcode = '28000';
  end if;
  if v_role not in ('admin', 'distributor') then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;

  select * into v_to from organizations where id = p_to_org;
  if not found
     or (v_role = 'admin' and v_to.type <> 'distributor')
     or (v_role = 'distributor' and (v_to.type <> 'dealer' or v_to.parent_id <> v_org)) then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;

  if p_ranges is null or jsonb_typeof(p_ranges) <> 'array' or jsonb_array_length(p_ranges) = 0 then
    raise exception 'RANGE_INVALID' using errcode = '22023';
  end if;

  for v_item in select * from jsonb_array_elements(p_ranges) loop
    v_start    := v_item->>'start';
    v_end      := v_item->>'end';
    v_model    := nullif(trim(coalesce(v_item->>'model_code', '')), '');
    v_repl     := coalesce((v_item->>'replacement')::boolean, false);
    v_replaces := case when v_repl then coalesce(v_item->>'replaces_model', '') else null end;

    if v_start is null or v_end is null
       or v_start !~ '^[0-9]{8}$' or v_end !~ '^[0-9]{8}$' or v_end < v_start then
      raise exception 'RANGE_INVALID' using errcode = '22023';
    end if;
    if v_model is null or not exists (select 1 from pump_models where code = v_model) then
      raise exception 'TYPE_REQUIRED' using errcode = '22023';
    end if;
    if v_repl and v_replaces <> '' and v_replaces <> v_model then
      raise exception 'REPLACEMENT_TYPE_MISMATCH' using errcode = '22023';
    end if;

    v_expected := v_end::bigint - v_start::bigint + 1;

    v_id := case when v_role = 'admin'
              then 'TRF-'   || nextval('transfer_id_seq')
              else 'TRF-D-' || lpad(nextval('dealer_transfer_id_seq')::text, 4, '0')
            end;

    insert into transfers (id, from_org_id, to_org_id, serial_start, serial_end,
                           qty, status, created_at, shipped_at, delivered_at,
                           invoice_path, invoice_meta,
                           model_code, batch_id, is_replacement, replaces_model)
    values (v_id, v_org, p_to_org, v_start, v_end,
            v_expected, 'delivered', now(), now(), now(),
            p_invoice_path, p_invoice_meta,
            v_model, v_batch, v_repl, v_replaces)
    returning * into v_transfer;

    if v_role = 'admin' then
      -- A serial in this range that is in someone's stock but not admin's
      -- means two ranges of this same batch overlap, or the range was
      -- already sent. Pulling it in silently would move stock twice.
      if exists (
        select 1 from pumps
         where serial between v_start and v_end
           and received_via is not null
           and received_via in (select id from transfers where batch_id = v_batch and id <> v_id)
      ) then
        raise exception 'RANGE_INVALID' using errcode = '22023';
      end if;

      insert into pumps (serial, owner_org_id, status, manufactured_on,
                         received_on, received_via, model_code)
      select lpad(n::text, 8, '0'), p_to_org, 'in_stock', current_date,
             current_date, v_id, v_model
        from generate_series(v_start::bigint, v_end::bigint) as n
      on conflict (serial) do update
        set owner_org_id = p_to_org,
            status        = 'in_stock',
            received_on   = current_date,
            received_via  = v_id,
            model_code    = v_model,
            updated_at    = now()
        -- Only Admin's own unsold stock: a unit already with a distributor
        -- or dealer, or sold, is left where it is.
        where pumps.status = 'in_stock'
          and pumps.owner_org_id = v_org;

      -- Count what actually moved: the transfer says how many units it
      -- carried, and a replacement range has to deliver every unit it
      -- promises, or it would clear what is owed without sending anything.
      get diagnostics v_owned = row_count;
      if v_owned = 0 or (v_repl and v_owned <> v_expected) then
        raise exception 'RANGE_NOT_OWNED' using errcode = 'P0002';
      end if;
      if v_owned <> v_expected then
        v_expected := v_owned;
        update transfers set qty = v_owned where id = v_id
        returning * into v_transfer;
      end if;
    else
      -- Locked first, so a sale or another transfer of the same serials
      -- waits for this one instead of slipping in between count and move.
      perform 1
        from pumps
       where serial between v_start and v_end
         and owner_org_id = v_org
         for update;

      select count(*) into v_owned
        from pumps
       where serial between v_start and v_end
         and owner_org_id = v_org
         and status = 'in_stock';

      if v_owned <> v_expected then
        raise exception 'RANGE_NOT_OWNED' using errcode = 'P0002';
      end if;

      select count(*) into v_mismatch
        from pumps
       where serial between v_start and v_end
         and model_code is not null
         and model_code <> v_model;

      if v_mismatch > 0 then
        raise exception 'RANGE_TYPE_MISMATCH' using errcode = '22023';
      end if;

      update pumps
         set owner_org_id = p_to_org,
             received_on  = current_date,
             received_via = v_id,
             model_code   = coalesce(model_code, v_model),
             updated_at   = now()
       where serial between v_start and v_end
         and owner_org_id = v_org
         and status = 'in_stock';
    end if;

    v_total  := v_total + v_expected;
    v_ranges := v_ranges + 1;
    if v_repl then
      v_repl_total := v_repl_total + v_expected;
    end if;

    return next v_transfer;
  end loop;

  -- Replacements sent to this receiver, ever, may not exceed the faulty units
  -- it returned, per product type. Checked after the inserts so this batch
  -- counts too; raising rolls the whole batch back.
  if v_repl_total > 0 and exists (
    select 1
      from (select coalesce(t.replaces_model, '') as mc, sum(t.qty) as n
              from transfers t
             where t.from_org_id = v_org
               and t.to_org_id   = p_to_org
               and t.is_replacement
             group by 1) s
      left join (select coalesce(r.model_code, '') as mc, count(*) as n
                   from returns r
                  where r.from_org_id = p_to_org
                    and r.to_org_id   = v_org
                    and r.status <> 'rejected'
                  group by 1) rcv on rcv.mc = s.mc
     where s.n > coalesce(rcv.n, 0)
  ) then
    raise exception 'REPLACEMENT_EXCEEDS_OWED' using errcode = '22023';
  end if;

  -- A distributor passes on replacements; it does not make them. What it
  -- sends its dealers, ever, may not exceed the replacement units Admin sent
  -- it, per product type: Admin replaces first, then the distributor.
  if v_repl_total > 0
     and (select type from organizations where id = v_org) = 'distributor'
     and exists (
       select 1
         from (select coalesce(t.replaces_model, '') as mc, sum(t.qty) as n
                 from transfers t
                where t.from_org_id = v_org
                  and t.is_replacement
                group by 1) out_
         left join (select coalesce(t.replaces_model, '') as mc, sum(t.qty) as n
                      from transfers t
                     where t.to_org_id = v_org
                       and t.is_replacement
                     group by 1) in_ on in_.mc = out_.mc
        where out_.n > coalesce(in_.n, 0)
     ) then
    raise exception 'REPLACEMENT_NOT_RECEIVED' using errcode = '22023';
  end if;

  insert into notifications (org_id, title, body, kind, link)
  values (
    p_to_org,
    'Stock received',
    v_total || case when v_total = 1 then ' unit' else ' units' end
      || case when v_ranges > 1 then ' in ' || v_ranges || ' ranges' else '' end
      || ' from ' || (select name from organizations where id = v_org)
      || case when v_repl_total > 0
              then ' · ' || v_repl_total || ' as replacement for faulty units'
              else '' end
      || '.',
    'green',
    'incoming'
  );

  return;
end;
$$;

-- =============================================================================
-- return_faulty — send faulty units one level up the chain
-- =============================================================================
-- A dealer returns to its distributor; a distributor returns to admin. A unit
-- is "faulty" once a dealer has swapped it out for a farmer (status
-- 'replaced'). No approval step: ownership moves to the parent immediately,
-- and the parent then owes the sender the same number of units of the same
-- product type, sent back as replacement ranges on its next sale.
--
-- Raises: NOT_AUTHENTICATED, NOT_ALLOWED, NOTHING_TO_RETURN, NOT_YOUR_UNIT
create or replace function return_faulty(
  p_serials       text[],
  p_evidence_path text default null,
  p_note          text default null
)
returns setof returns
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org    text     := app_org_id();
  v_role   org_type := app_org_role();
  v_parent text;
  v_serial text;
  v_pump   pumps%rowtype;
  v_id     text;
  v_return returns%rowtype;
  v_count  int := 0;
begin
  if v_org is null then
    raise exception 'NOT_AUTHENTICATED' using errcode = '28000';
  end if;
  if v_role = 'admin' then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;

  select parent_id into v_parent from organizations where id = v_org;
  if v_parent is null and v_role = 'distributor' then
    v_parent := (select id from organizations where type = 'admin' limit 1);
  end if;
  if v_parent is null then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;

  -- An evidence photo must be one this org uploaded.
  if p_evidence_path is not null
     and p_evidence_path not like v_org || '/%' then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;

  if p_serials is null or coalesce(array_length(p_serials, 1), 0) = 0 then
    raise exception 'NOTHING_TO_RETURN' using errcode = '22023';
  end if;

  foreach v_serial in array p_serials loop
    select * into v_pump from pumps where serial = v_serial for update;
    if not found or v_pump.owner_org_id <> v_org or v_pump.status <> 'replaced' then
      raise exception 'NOT_YOUR_UNIT' using errcode = 'P0002';
    end if;

    v_id := 'RTN-' || lpad(nextval('return_id_seq')::text, 4, '0');

    insert into returns (id, serial, dealer_org_id, from_org_id, to_org_id,
                         model_code, reason, status, evidence_path, resolved_at)
    values (v_id, v_serial, v_org, v_org, v_parent,
            v_pump.model_code,
            coalesce(nullif(trim(p_note), ''), 'Faulty unit'),
            'accepted', p_evidence_path, now())
    returning * into v_return;

    update pumps
       set owner_org_id = v_parent,
           received_on  = current_date,
           updated_at   = now()
     where serial = v_serial;

    v_count := v_count + 1;
    return next v_return;
  end loop;

  insert into notifications (org_id, title, body, kind, link)
  values (
    v_parent,
    'Faulty units returned',
    (select name from organizations where id = v_org) || ' returned ' || v_count
      || case when v_count = 1 then ' faulty unit' else ' faulty units' end
      || '. Send replacements with your next sale.',
    'red',
    'faulty'
  );

  return;
end;
$$;

-- =============================================================================
-- faulty_owed — replacements the caller still owes, per sender and type
-- =============================================================================
create or replace function faulty_owed()
returns table (
  org_id      text,
  org_name    text,
  model_code  text,
  model_label text,
  received    int,
  replaced    int,
  owed        int
)
language sql
stable
security definer
set search_path = public
as $$
  with recv as (
    select r.from_org_id as org_id, coalesce(r.model_code, '') as mc, count(*)::int as n
      from returns r
     where r.to_org_id = app_org_id()
       and r.status <> 'rejected'
     group by 1, 2
  ), sent as (
    select t.to_org_id as org_id, coalesce(t.replaces_model, '') as mc, sum(t.qty)::int as n
      from transfers t
     where t.from_org_id = app_org_id()
       and t.is_replacement
     group by 1, 2
  )
  select recv.org_id,
         o.name,
         nullif(recv.mc, ''),
         pm.label,
         recv.n,
         coalesce(sent.n, 0),
         greatest(recv.n - coalesce(sent.n, 0), 0)
    from recv
    left join sent on sent.org_id = recv.org_id and sent.mc = recv.mc
    join organizations o on o.id = recv.org_id
    left join pump_models pm on pm.code = recv.mc
   order by o.name, pm.label nulls last;
$$;

-- =============================================================================
-- faulty_pending — a dealer's own view: faulty units it swapped out of its
-- stock, and how many replacements its distributor has sent back
-- =============================================================================
-- The mirror of faulty_owed(). Each warranty swap puts a faulty unit in the
-- distributor's hands and takes a good one out of the dealer's stock, so the
-- dealer is short by that many until replacement transfers arrive.
create or replace function faulty_pending()
returns table (
  model_code  text,
  model_label text,
  swapped     int,
  received    int,
  pending     int
)
language sql
stable
security definer
set search_path = public
as $$
  with sent as (
    select coalesce(r.model_code, '') as mc, count(*)::int as n
      from returns r
     where r.from_org_id = app_org_id()
       and r.status <> 'rejected'
     group by 1
  ), got as (
    select coalesce(t.replaces_model, '') as mc, sum(t.qty)::int as n
      from transfers t
     where t.to_org_id = app_org_id()
       and t.is_replacement
     group by 1
  )
  select nullif(sent.mc, ''),
         pm.label,
         sent.n,
         coalesce(got.n, 0),
         greatest(sent.n - coalesce(got.n, 0), 0)
    from sent
    left join got on got.mc = sent.mc
    left join pump_models pm on pm.code = sent.mc
   order by pm.label nulls last;
$$;

-- =============================================================================
-- replacements_ready — what a distributor can pass on to its dealers
-- =============================================================================
-- Replacement units Admin has sent the caller, the ones the caller has
-- already sent on to its dealers, and what is left, per product type.
create or replace function replacements_ready()
returns table (
  model_code  text,
  model_label text,
  received    int,
  sent        int,
  available   int
)
language sql
stable
security definer
set search_path = public
as $$
  with in_ as (
    select coalesce(t.replaces_model, '') as mc, sum(t.qty)::int as n
      from transfers t
     where t.to_org_id = app_org_id()
       and t.is_replacement
     group by 1
  ), out_ as (
    select coalesce(t.replaces_model, '') as mc, sum(t.qty)::int as n
      from transfers t
     where t.from_org_id = app_org_id()
       and t.is_replacement
     group by 1
  ), keys as (
    select mc from in_ union select mc from out_
  )
  select nullif(k.mc, ''),
         pm.label,
         coalesce(in_.n, 0),
         coalesce(out_.n, 0),
         greatest(coalesce(in_.n, 0) - coalesce(out_.n, 0), 0)
    from keys k
    left join in_  on in_.mc  = k.mc
    left join out_ on out_.mc = k.mc
    left join pump_models pm on pm.code = k.mc
   order by pm.label nulls last;
$$;

-- =============================================================================
-- serial_lookup — warranty check for any role, across a replacement
-- =============================================================================
-- Returns the pump, the warranty (sale) it is covered by, and both ends of a
-- warranty swap: `replaced_by` (this unit was swapped out for that one) and
-- `replaced_from` (this unit took over from that one). The sale is found by
-- following `replaced_by`, since replace_unit() repoints the sale at the new
-- serial. Null when the serial is unknown or outside the caller's network.
create or replace function serial_lookup(p_serial text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_pump  pumps%rowtype;
  v_from  pumps%rowtype;
  v_chain text;
  v_next  text;
  v_sale  sales%rowtype;
  v_label text;
begin
  select * into v_pump from pumps where serial = p_serial;
  if not found then
    return null;
  end if;

  select * into v_from from pumps where replaced_by = p_serial limit 1;

  v_chain := p_serial;
  for i in 1..10 loop
    exit when exists (select 1 from sales where serial = v_chain);
    select replaced_by into v_next from pumps where serial = v_chain;
    exit when v_next is null;
    v_chain := v_next;
  end loop;
  select * into v_sale from sales where serial = v_chain;

  if not (
    app_can_see_org(v_pump.owner_org_id)
    or (v_sale.dealer_org_id is not null and app_can_see_org(v_sale.dealer_org_id))
  ) then
    return null;
  end if;

  select label into v_label from pump_models where code = v_pump.model_code;

  return jsonb_build_object(
    'serial',           v_pump.serial,
    'owner_org_id',     v_pump.owner_org_id,
    'status',           v_pump.status,
    'batch',            v_pump.batch,
    'received_on',      v_pump.received_on,
    'model_code',       v_pump.model_code,
    'model_label',      v_label,
    'replaced_by',      v_pump.replaced_by,
    'replaced_on',      v_pump.replaced_on,
    'replaced_from',    v_from.serial,
    'replaced_from_on', v_from.replaced_on,
    'sale', case when v_sale.id is null then null
                 else to_jsonb(v_sale) || jsonb_build_object(
                   'dealer_name',
                   (select name from organizations where id = v_sale.dealer_org_id))
            end
  );
end;
$$;

-- =============================================================================
-- serial_history — adds the warranty swap and the faulty returns
-- =============================================================================
create or replace function serial_history(p_serial text)
returns table (stage text, who text, occurred_on date)
language sql
stable
security definer
set search_path = public
as $$
  select h.stage, h.who, h.occurred_on from (
    select 'Manufactured' as stage,
           'Batch ' || coalesce(p.batch, '—') as who,
           p.manufactured_on as occurred_on,
           0 as rank
      from pumps p where p.serial = p_serial

    union all
    select case o_from.type
             when 'admin' then 'Admin → Distributor'
             else 'Distributor → Dealer'
           end,
           o_to.name || ' · ' || t.id,
           t.delivered_at::date,
           1
      from transfers t
      join organizations o_from on o_from.id = t.from_org_id
      join organizations o_to   on o_to.id   = t.to_org_id
     where p_serial between t.serial_start and t.serial_end

    union all
    select 'Sold to farmer',
           s.farmer_name || ' · ' || s.farmer_mobile,
           s.sold_on,
           2
      from sales s where s.serial = p_serial

    union all
    select 'Replaced under warranty',
           'Swapped for ' || p.replaced_by,
           p.replaced_on,
           3
      from pumps p
     where p.serial = p_serial and p.replaced_by is not null

    union all
    select 'Replacement unit',
           'Took over from ' || p.serial,
           p.replaced_on,
           3
      from pumps p
     where p.replaced_by = p_serial

    union all
    select 'Returned as faulty',
           o_from.name || ' → ' || o_to.name,
           r.created_at::date,
           4
      from returns r
      join organizations o_from on o_from.id = r.from_org_id
      join organizations o_to   on o_to.id   = r.to_org_id
     where r.serial = p_serial
  ) h
  -- SECURITY DEFINER skips RLS, and this history carries the farmer's name
  -- and mobile. Only callers who could look the serial up may read it.
  where serial_lookup(p_serial) is not null
  order by h.rank, h.occurred_on nulls last;
$$;

-- =============================================================================
-- Realtime — lets every screen update without reopening the app
-- =============================================================================
-- postgres_changes events respect RLS, so each client only hears about rows it
-- could already read.
do $$
declare
  t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['notifications', 'pumps', 'transfers', 'sales',
                             'returns', 'organizations', 'pump_models'] loop
      begin
        execute format('alter publication supabase_realtime add table %I', t);
      exception when duplicate_object then null;
      end;
    end loop;
  end if;
end $$;

-- =============================================================================
-- replace_unit — the faulty unit goes straight to the distributor
-- =============================================================================
-- A dealer never holds or escalates a swapped-out unit: the swap itself
-- returns it to the dealer's distributor (a returns row, ownership moved, and
-- the distributor notified), exactly as return_faulty would.
--
-- Raises: NOT_SOLD_BY_YOU, SALE_ALREADY_REPLACED, REPLACEMENT_NOT_IN_STOCK
create or replace function replace_unit(
  p_damaged_serial     text,
  p_replacement_serial text
)
returns sales
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org  text := app_org_id();
  v_sale sales%rowtype;
begin
  select * into v_sale
    from sales
   where serial = p_damaged_serial
     and dealer_org_id = v_org
     for update;

  if not found then
    raise exception 'NOT_SOLD_BY_YOU' using errcode = 'P0002';
  end if;

  -- One replacement per sale. The sale follows the farmer onto the new unit,
  -- so a sale on a unit that itself replaced another has had its swap.
  if exists (select 1 from pumps where replaced_by = p_damaged_serial) then
    raise exception 'SALE_ALREADY_REPLACED' using errcode = '22023';
  end if;

  if not exists (
    select 1 from pumps
     where serial = p_replacement_serial
       and owner_org_id = v_org
       and status = 'in_stock'
  ) then
    raise exception 'REPLACEMENT_NOT_IN_STOCK' using errcode = 'P0002';
  end if;

  update pumps
     set status      = 'replaced',
         replaced_by = p_replacement_serial,
         replaced_on = current_date,
         updated_at  = now()
   where serial = p_damaged_serial;

  update pumps set status = 'sold', updated_at = now()
   where serial = p_replacement_serial;

  update sales
     set serial = p_replacement_serial
   where id = v_sale.id
  returning * into v_sale;

  -- A dealer without a distributor (its distributor was removed) keeps the
  -- unit rather than having the farmer's swap fail.
  if exists (
    select 1 from organizations where id = v_org and parent_id is not null
  ) then
    perform return_faulty(
      array[p_damaged_serial],
      null,
      'Replaced with ' || p_replacement_serial
    );
  end if;

  return v_sale;
end;
$$;

-- One-time catch-up: swapped-out units still sitting with a dealer from
-- before this rule go to that dealer's distributor now. Re-running finds
-- none left, so it is safe to apply again.
do $$
declare
  v_pump   pumps%rowtype;
  v_parent text;
begin
  for v_pump in
    select p.* from pumps p
      join organizations o on o.id = p.owner_org_id
     where p.status = 'replaced' and o.type = 'dealer'
       -- A unit Admin already compensated through the old escalation flow
       -- is not owed again.
       and not exists (
         select 1 from returns r
          where r.serial = p.serial
            and r.status = 'accepted'
            and r.replacement_serial is not null
       )
  loop
    select parent_id into v_parent from organizations where id = v_pump.owner_org_id;
    continue when v_parent is null;
    insert into returns (id, serial, dealer_org_id, from_org_id, to_org_id,
                         model_code, reason, status, resolved_at)
    values ('RTN-' || lpad(nextval('return_id_seq')::text, 4, '0'),
            v_pump.serial, v_pump.owner_org_id, v_pump.owner_org_id, v_parent,
            v_pump.model_code, 'Faulty unit', 'accepted', now());
    update pumps
       set owner_org_id = v_parent, received_on = current_date, updated_at = now()
     where serial = v_pump.serial;
  end loop;
end;
$$;
