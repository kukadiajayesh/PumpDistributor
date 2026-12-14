-- =============================================================================
-- Pump Warranty App — seed data
-- =============================================================================
-- Apply after schema.sql and policies.sql. Safe to re-run: every statement is
-- idempotent and the script starts by clearing the app tables.
--
-- Mirrors lib/data/mock_data.dart so the app looks identical against a real
-- database. Where the prototype's tables contradicted each other (sold serials
-- that fell outside any transfer range), the seed adds the missing historic
-- transfer paperwork so chain-of-custody lookups actually resolve.
--
-- Demo accounts — all with password `pump1234`, matching the three demo
-- buttons on the sign-in screen:
--   admin@pumpco.in             ADM-001  admin
--   distributor@krishnaagri.in  DST-014  distributor
--   dealer@saipump.in           DLR-108  dealer
-- =============================================================================

begin;

-- The nine notifications below are demo history, not events. With the
-- `notifications_push` trigger live they would each POST to send-push and,
-- once a real Firebase key is configured, fan five "Damaged unit escalated"
-- style alerts out to whatever real devices the admins are signed in on —
-- every time anyone re-seeds. Silenced for the duration of this script and
-- restored before it commits; guarded because a database that has not had
-- schema.sql applied yet has no such trigger to disable.
do $$ begin
  if exists (select 1 from pg_trigger where tgname = 'notifications_push') then
    alter table notifications disable trigger notifications_push;
  end if;
end $$;

truncate notifications, returns, sales, transfers, pumps, pump_models restart identity cascade;
delete from profiles;
delete from organizations;

-- -------------------------------------------------------- organizations ---
-- The first three addresses match the demo auth users created below, so those
-- orgs point at accounts that really exist. The rest are placeholders — they
-- have no login, which is also what makes them safe to re-onboard against.
insert into organizations (id, type, name, place, mobile, email, gst, initials, parent_id) values
  ('ADM-001', 'admin',       'Sai Pumps Manufacturing', 'Kolhapur, MH',   '90000 00001', 'admin@pumpco.in',            '27AAAPS0000A1Z1', 'SP', null),

  ('DST-014', 'distributor', 'Krishna Agri Distributors', 'Nashik, MH',      '99000 14014', 'distributor@krishnaagri.in',  '27AABCK1111B1Z2', 'KA', 'ADM-001'),
  ('DST-011', 'distributor', 'Godavari Pumps & Motors',   'Aurangabad, MH',  '99000 11011', 'office@godavaripumps.in',     '27AABCG2222C1Z3', 'GP', 'ADM-001'),
  ('DST-009', 'distributor', 'Sahyadri Irrigation Co.',   'Satara, MH',      '99000 09009', 'office@sahyadriirrigation.in','27AABCS3333D1Z4', 'SI', 'ADM-001'),
  ('DST-006', 'distributor', 'Bhima Borewell Supply',     'Solapur, MH',     '99000 06006', 'office@bhimaborewell.in',     '27AABCB4444E1Z5', 'BB', 'ADM-001'),

  ('DLR-108', 'dealer', 'Sai Pump Center',    'Sinnar',  '99700 12238', 'dealer@saipump.in',         null, 'SP', 'DST-014'),
  ('DLR-102', 'dealer', 'Jai Kisan Traders',  'Niphad',  '98815 40092', 'owner@jaikisantraders.in',  null, 'JK', 'DST-014'),
  ('DLR-096', 'dealer', 'Annapurna Agro',     'Dindori', '97640 71155', 'owner@annapurnaagro.in',    null, 'AA', 'DST-014'),
  ('DLR-091', 'dealer', 'Balaji Borewell',    'Yeola',   '90280 33471', 'owner@balajiborewell.in',   null, 'BB', 'DST-014');

-- ------------------------------------------------------- demo auth users ---
-- Creates the auth.users + auth.identities pair Supabase's email provider
-- expects, then the profile that binds each user to an organization.
do $$
declare
  v_accounts constant text[][] := array[
    ['admin@pumpco.in',            'ADM-001', 'admin',       'Anil Kulkarni'],
    ['distributor@krishnaagri.in', 'DST-014', 'distributor', 'Krishna Agri Distributors'],
    ['dealer@saipump.in',          'DLR-108', 'dealer',      'Sai Pump Center']
  ];
  v_row   text[];
  v_uid   uuid;
begin
  foreach v_row slice 1 in array v_accounts loop
    -- Reuse the existing user when the seed is re-run, so ids stay stable.
    select id into v_uid from auth.users where email = v_row[1];

    if v_uid is null then
      v_uid := gen_random_uuid();

      -- The token columns must be '' and never NULL. GoTrue scans them into
      -- Go strings, and a NULL there fails the scan for the *whole row*, which
      -- surfaces at /auth/v1/token as a 500 "Database error querying schema"
      -- for this user while unknown emails still return a clean 400. Postgres
      -- leaves them NULL by default, so they are set explicitly.
      insert into auth.users (
        instance_id, id, aud, role, email, encrypted_password,
        email_confirmed_at, created_at, updated_at,
        raw_app_meta_data, raw_user_meta_data,
        confirmation_token, recovery_token,
        email_change, email_change_token_new, email_change_token_current,
        phone_change, phone_change_token, reauthentication_token
      ) values (
        '00000000-0000-0000-0000-000000000000', v_uid, 'authenticated', 'authenticated',
        v_row[1], crypt('pump1234', gen_salt('bf')),
        now(), now(), now(),
        '{"provider":"email","providers":["email"]}'::jsonb,
        jsonb_build_object('full_name', v_row[4], 'password_set', true),
        '', '',
        '', '', '',
        '', '', ''
      );

      insert into auth.identities (
        id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
      ) values (
        gen_random_uuid(), v_uid, v_uid::text,
        jsonb_build_object('sub', v_uid::text, 'email', v_row[1], 'email_verified', true),
        'email', now(), now(), now()
      );
    else
      -- Keep the demo password in sync if the account already existed, and
      -- repair the token columns on rows written by an earlier seed that left
      -- them NULL (see the note on the insert above).
      update auth.users
         set encrypted_password = crypt('pump1234', gen_salt('bf')),
             email_confirmed_at = coalesce(email_confirmed_at, now()),
             raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
                                  || '{"password_set": true}'::jsonb,
             confirmation_token         = coalesce(confirmation_token, ''),
             recovery_token             = coalesce(recovery_token, ''),
             email_change               = coalesce(email_change, ''),
             email_change_token_new     = coalesce(email_change_token_new, ''),
             email_change_token_current = coalesce(email_change_token_current, ''),
             phone_change               = coalesce(phone_change, ''),
             phone_change_token         = coalesce(phone_change_token, ''),
             reauthentication_token     = coalesce(reauthentication_token, '')
       where id = v_uid;
    end if;

    insert into profiles (id, org_id, role, full_name)
    values (v_uid, v_row[2], v_row[3]::org_type, v_row[4])
    on conflict (id) do update
      set org_id = excluded.org_id,
          role   = excluded.role,
          full_name = excluded.full_name;
  end loop;
end $$;

-- ----------------------------------------------------------- pump models ---
insert into pump_models (code, label, hp, stages) values
  ('V4-1.5-12', 'V4 · 1.5 HP · 12 stage', 1.5, 12),
  ('V4-2.0-14', 'V4 · 2 HP · 14 stage',   2.0, 14);

-- ----------------------------------------------------------------- pumps ---
-- Everything manufactured starts owned by the factory; transfers below move it.
-- Batch 0626 = week 26 of 2026, matching the serial prefix the UI shows.
insert into pumps (serial, model_code, batch, manufactured_on, owner_org_id, status)
select
  lpad(n::text, 8, '0'),
  case when n % 9 = 0 then 'V4-2.0-14' else 'V4-1.5-12' end,
  '0626',
  date '2026-06-25',
  'ADM-001',
  'in_stock'
from generate_series(6259451, 6260540) as n;

-- ------------------------------------------------------------- transfers ---
insert into transfers (id, from_org_id, to_org_id, serial_start, serial_end, qty, status, created_at, shipped_at, delivered_at) values
  -- historic factory -> distributor movements
  ('TRF-2240', 'ADM-001', 'DST-014', '06259851', '06259950', 100, 'delivered', '2026-06-28', '2026-06-29', '2026-07-01'),
  ('TRF-2258', 'ADM-001', 'DST-014', '06259451', '06259650', 200, 'delivered', '2026-07-15', '2026-07-16', '2026-07-18'),
  ('TRF-2261', 'ADM-001', 'DST-014', '06260001', '06260100', 100, 'delivered', '2026-07-24', '2026-07-25', '2026-07-26'),
  ('TRF-2262', 'ADM-001', 'DST-014', '06260101', '06260340', 240, 'delivered', '2026-07-26', '2026-07-26', '2026-07-27'),

  ('TRF-2260', 'ADM-001', 'DST-011', '06259801', '06259900', 100, 'delivered', '2026-07-22', '2026-07-22', '2026-07-22'),
  ('TRF-2264', 'ADM-001', 'DST-014', '06260341', '06260490', 150, 'delivered', '2026-07-29', '2026-07-29', '2026-07-29'),
  ('TRF-2259', 'ADM-001', 'DST-009', '06259651', '06259800', 150, 'delivered', '2026-07-21', '2026-07-21', '2026-07-21'),
  ('TRF-2266', 'ADM-001', 'DST-014', '06260491', '06260540',  50, 'delivered', '2026-07-30', '2026-07-30', '2026-07-30'),

  -- distributor -> dealer, matching the on-hand counts assigned below
  ('TRF-D-0883', 'DST-014', 'DLR-096', '06260175', '06260186', 12, 'delivered', '2026-07-23', '2026-07-23', '2026-07-24'),
  ('TRF-D-0882', 'DST-014', 'DLR-102', '06260147', '06260174', 28, 'delivered', '2026-07-25', '2026-07-25', '2026-07-26'),
  ('TRF-D-0881', 'DST-014', 'DLR-108', '06260101', '06260146', 46, 'delivered', '2026-07-27', '2026-07-27', '2026-07-28');

-- ------------------------------------------------------- current holdings ---
-- Ownership is assigned as an explicit end state rather than by replaying the
-- transfer log. The prototype's tables are self-contradictory on that point —
-- 06260008 is shown sold on Jul 8 from TRF-2261, which is dated Jul 24 — so
-- replaying chronologically would leave those serials at the factory and the
-- dealer screens empty. A real deployment has history predating the seeded
-- transfer window anyway; only `pumps.owner_org_id` is treated as the truth.
-- Distributor ranges are applied first, then the dealer ranges carved out of
-- them, so the narrower assignment wins.

-- Everything the distributor has taken delivery of.
update pumps set owner_org_id = 'DST-014', received_on = date '2026-07-18', received_via = 'TRF-2258'
 where serial between '06259451' and '06259650';
update pumps set owner_org_id = 'DST-014', received_on = date '2026-07-01', received_via = 'TRF-2240'
 where serial between '06259851' and '06259950';
update pumps set owner_org_id = 'DST-014', received_on = date '2026-07-26', received_via = 'TRF-2261'
 where serial between '06260001' and '06260100';
update pumps set owner_org_id = 'DST-014', received_on = date '2026-07-27', received_via = 'TRF-2262'
 where serial between '06260101' and '06260340';

-- Dealer holdings carved out of it. Counts are chosen to land exactly on the
-- on-hand figures the designs show: 46 / 28 / 12 / 0.
update pumps set owner_org_id = 'DLR-108', received_on = date '2026-07-28', received_via = 'TRF-D-0881'
 where serial between '06260101' and '06260146';   -- 46
update pumps set owner_org_id = 'DLR-102', received_on = date '2026-07-26', received_via = 'TRF-D-0882'
 where serial between '06260147' and '06260174';   -- 28
update pumps set owner_org_id = 'DLR-096', received_on = date '2026-07-24', received_via = 'TRF-D-0883'
 where serial between '06260175' and '06260186';   -- 12
-- DLR-091 intentionally holds nothing: it backs the empty-stock state.

-- Sold units sit with the dealer that sold them, as status 'sold', so they
-- never count towards on-hand stock but still resolve for warranty lookups.
-- Kept outside the on-hand ranges above so the 46 / 28 / 12 figures hold.
update pumps set owner_org_id = 'DLR-108'
 where serial in ('06260014', '06260011', '06259904',
                  '06259905', '06259906', '06259907');
update pumps set owner_org_id = 'DLR-102'
 where serial in ('06260008', '06259877', '06259878', '06259879');
update pumps set owner_org_id = 'DLR-096'
 where serial in ('06259912', '06259913');

-- Units swapped out under warranty. They stay with the dealer as 'replaced',
-- which is exactly what the escalation screen offers as "damaged units held by
-- you", and they do not count as stock.
update pumps set owner_org_id = 'DLR-108', status = 'replaced',
                 replaced_by = '06260101', replaced_on = current_date - 9
 where serial = '06259901';
update pumps set owner_org_id = 'DLR-108', status = 'replaced',
                 replaced_by = '06260102', replaced_on = current_date - 7
 where serial = '06259902';
update pumps set owner_org_id = 'DLR-108', status = 'replaced',
                 replaced_by = '06260103', replaced_on = current_date - 4
 where serial = '06259903';
update pumps set owner_org_id = 'DLR-102', status = 'replaced',
                 replaced_by = '06260147', replaced_on = current_date - 5
 where serial = '06259871';
update pumps set owner_org_id = 'DLR-096', status = 'replaced',
                 replaced_by = '06260175', replaced_on = current_date - 3
 where serial = '06259911';

-- ----------------------------------------------------------------- sales ---
-- Fixed-date sales matching the dates the designs show.
insert into sales (serial, dealer_org_id, farmer_name, farmer_mobile, sold_on, warranty_months, warranty_end) values
  ('06260014', 'DLR-108', 'Ramesh Patil',   '98604 22317', '2026-07-12', 12, '2027-07-12'),
  ('06260011', 'DLR-108', 'Sunita Jadhav',  '97655 10298', '2026-07-10',  6, '2027-01-10'),
  ('06260008', 'DLR-102', 'Vikas Shinde',   '99224 77410', '2026-07-08', 12, '2027-07-08'),
  ('06259912', 'DLR-096', 'Anil Deshmukh',  '90495 66123', '2026-07-03',  3, '2026-10-03'),
  ('06259904', 'DLR-108', 'Mangal Kale',    '98811 30945', '2026-06-28', 12, '2027-06-28'),
  ('06259877', 'DLR-102', 'Dattatray More', '97300 55218', '2026-06-24',  6, '2026-12-24');

-- Sales anchored inside the current month, so "this month" on the dashboards
-- reads the same whether the seed is applied on the 2nd or the 28th. least()
-- keeps them from landing in the future near the start of a month.
with dated as (
  select
    least(date_trunc('month', current_date)::date + offset_days, current_date) as sold_on,
    serial, dealer_org_id, farmer_name, farmer_mobile, months
  from (values
    ('06259905', 'DLR-108', 'Kavita Pawar',  '98220 11934', 0, 12),
    ('06259906', 'DLR-108', 'Sachin Thorat', '97668 40021', 1,  6),
    ('06259907', 'DLR-108', 'Nitin Bhosale', '90110 87345', 2, 12),
    ('06259878', 'DLR-102', 'Prakash Sable', '99870 22415', 1, 12),
    ('06259879', 'DLR-102', 'Asha Gaikwad',  '98330 55178', 3,  3),
    ('06259913', 'DLR-096', 'Ganesh Wagh',   '97112 63390', 2,  6)
  ) as t(serial, dealer_org_id, farmer_name, farmer_mobile, offset_days, months)
)
insert into sales (serial, dealer_org_id, farmer_name, farmer_mobile, sold_on, warranty_months, warranty_end)
select serial, dealer_org_id, farmer_name, farmer_mobile, sold_on, months,
       (sold_on + make_interval(months => months))::date
  from dated;

update pumps p
   set status = 'sold', updated_at = now()
  from sales s
 where p.serial = s.serial;

-- --------------------------------------------------------------- returns ---
-- The escalations queue on the admin returns screen. Each one points at a unit
-- the dealer swapped out and still holds ('replaced' above), which is the state
-- the escalate flow actually produces. 06259903 is deliberately left
-- un-escalated so the escalate screen has something to submit.
insert into returns (id, serial, dealer_org_id, reason, status, created_at, resolved_at) values
  ('RTN-0042', '06259901', 'DLR-108', 'Motor winding burnt',        'pending',  now() - interval '6 days', null),
  ('RTN-0041', '06259871', 'DLR-102', 'Impeller cracked on install','pending',  now() - interval '4 days', null),
  ('RTN-0040', '06259902', 'DLR-108', 'Cable joint leaking',        'pending',  now() - interval '3 days', null),
  ('RTN-0039', '06259911', 'DLR-096', 'No suction after 2 weeks',   'accepted', now() - interval '2 days', now() - interval '1 day');

-- --------------------------------------------------------- notifications ---
insert into notifications (org_id, audience, title, body, kind, created_at) values
  (null, 'admin',  'Damaged unit escalated',       'Sai Pump Center escalated 06260102 — motor winding burnt.',        'red',     now() - interval '2 hours'),
  (null, 'admin',  'Delivery confirmed',           'Krishna Agri confirmed Transfer · 100 units received.',            'green',   now() - interval '1 day'),
  (null, 'admin',  'Transfer awaiting shipment',   'Transfer to Sahyadri Irrigation has been created for 2 days.',     'orange',  now() - interval '2 days'),
  (null, 'admin',  '18 warranties expiring',       'Units sold in Aug 2025 with 12-month cover expire this month.',    'cerulean',now() - interval '3 days'),
  (null, 'admin',  'New dealer added',             'Godavari Pumps added Balaji Agro Agency.',                         'muted',   now() - interval '10 days'),

  ('DLR-108', null, 'Stock received',              '46 units · 06260101 – 06260146 from Krishna Agri.',                'green',   now() - interval '8 days'),
  ('DLR-108', null, 'Escalation accepted',         'Admin accepted Escalation · credit note issued.',                  'green',   now() - interval '2 days'),
  ('DLR-108', null, '4 warranties expire this month', 'Units sold Aug 2025 with 12-month cover.',                      'orange',  now() - interval '3 days'),
  ('DLR-108', null, 'Escalation rejected',         'Escalation rejected — damage outside warranty terms.',             'red',     now() - interval '14 days');

do $$ begin
  if exists (select 1 from pg_trigger where tgname = 'notifications_push') then
    alter table notifications enable trigger notifications_push;
  end if;
end $$;

commit;

-- ----------------------------------------------------------------- checks ---
-- Expected distribution of the 1,090 seeded serials:
--   ADM-001  in_stock 450   (not yet delivered, incl. created/shipped ranges)
--   DST-014  in_stock 537   (delivered ranges less the dealer allocations)
--   DLR-108  in_stock  46   sold 6   replaced 3
--   DLR-102  in_stock  28   sold 4   replaced 1
--   DLR-096  in_stock  12   sold 2   replaced 1
--   DLR-091  in_stock   0            (backs the empty-stock screen)
select owner_org_id, status, count(*)
  from pumps
 group by 1, 2
 order by 1, 2;
