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
  gst         text,
  initials    text,
  parent_id   text references organizations (id),
  created_at  timestamptz not null default now()
);

create index if not exists organizations_parent_idx on organizations (parent_id);
create index if not exists organizations_type_idx   on organizations (type);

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
-- distributor sees itself and its dealers, a dealer sees only itself.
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
    when 'dealer'      then target_org = app_org_id()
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
-- confirm_transfer — distributor/dealer accepts an incoming range
-- =============================================================================
-- Moves every serial in the transfer's range to the receiving org and marks the
-- transfer delivered. Used by the incoming-stock screen.
create or replace function confirm_transfer(p_transfer_id text)
returns transfers
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org      text := app_org_id();
  v_transfer transfers%rowtype;
begin
  select * into v_transfer from transfers where id = p_transfer_id for update;

  if not found or v_transfer.to_org_id <> v_org then
    raise exception 'NOT_YOURS' using errcode = 'P0002';
  end if;

  if v_transfer.status = 'delivered' then
    return v_transfer;
  end if;

  update pumps
     set owner_org_id = v_transfer.to_org_id,
         received_on  = current_date,
         received_via = v_transfer.id,
         updated_at   = now()
   where serial between v_transfer.serial_start and v_transfer.serial_end
     and owner_org_id = v_transfer.from_org_id;

  update transfers
     set status = 'delivered', delivered_at = now()
   where id = p_transfer_id
  returning * into v_transfer;

  return v_transfer;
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
  range_start  text,
  range_end    text,
  qty          int,
  transfer_id  text,
  received_on  date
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
  )
  select
    min(serial),
    max(serial),
    count(*)::int,
    received_via,
    max(received_on)
  from held
  group by island, received_via
  order by max(received_on) desc nulls last, min(serial);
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
  select 'Manufactured',
         'Batch ' || coalesce(p.batch, '—'),
         p.manufactured_on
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
     and t.status = 'delivered'

  union all
  select 'Sold to farmer',
         s.farmer_name || ' · ' || s.farmer_mobile,
         s.sold_on
    from sales s where s.serial = p_serial

  order by 3 nulls last;
$$;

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
