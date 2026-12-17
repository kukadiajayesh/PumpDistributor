-- =============================================================================
-- Pump Warranty App — row level security
-- =============================================================================
-- Apply after schema.sql.
--
-- The rule everywhere is the same, via app_can_see_org():
--   admin        -> the whole network
--   distributor  -> itself, the dealers whose parent_id is it, and its own parent
--   dealer       -> itself and its own parent
--
-- Writes are deliberately narrower than reads: dealers never UPDATE pumps or
-- INSERT sales directly, they go through sell_pump(), which is SECURITY
-- DEFINER and does the checks in one transaction. Keeping the table grants
-- read-only means a compromised client cannot mint a sale for stock it does
-- not hold.
-- =============================================================================

alter table organizations  enable row level security;
alter table profiles       enable row level security;
alter table pump_models    enable row level security;
alter table pumps          enable row level security;
alter table transfers      enable row level security;
alter table sales          enable row level security;
alter table returns        enable row level security;
alter table notifications  enable row level security;

-- ------------------------------------------------------------- profiles ---
drop policy if exists profiles_self_read on profiles;
create policy profiles_self_read on profiles
  for select using (id = auth.uid());

-- Admin can see the user list (Users & roles on the profile screen).
drop policy if exists profiles_admin_read on profiles;
create policy profiles_admin_read on profiles
  for select using (app_org_role() = 'admin');

-- -------------------------------------------------------- organizations ---
drop policy if exists organizations_read on organizations;
create policy organizations_read on organizations
  for select using (app_can_see_org(id));

-- A distributor onboards its own dealers; admin onboards distributors.
drop policy if exists organizations_insert on organizations;
create policy organizations_insert on organizations
  for insert with check (
    (app_org_role() = 'admin'       and type = 'distributor')
    or
    (app_org_role() = 'distributor' and type = 'dealer' and parent_id = app_org_id())
  );

drop policy if exists organizations_update on organizations;
create policy organizations_update on organizations
  for update using (
    app_org_role() = 'admin'
    or id = app_org_id()
    or (app_org_role() = 'distributor' and parent_id = app_org_id())
  ) with check (
    app_org_role() = 'admin'
    or id = app_org_id()
    or (app_org_role() = 'distributor' and parent_id = app_org_id())
  );

-- The policy above says *which rows* a user may edit; it cannot say which
-- columns. Without this a dealer could point its own parent_id at another
-- distributor and start reading that distributor's stock, or change its type.
-- Profile edits (name, place, mobile, GST, avatar) stay open; the identity and
-- position in the chain change only for admin, or for the service role used by
-- the invite-org function (no auth.uid()).
create or replace function organizations_guard_identity()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is not null
     and app_org_role() is distinct from 'admin'
     and (new.id        is distinct from old.id
       or new.type      is distinct from old.type
       or new.parent_id is distinct from old.parent_id
       or new.email     is distinct from old.email) then
    raise exception 'NOT_ALLOWED' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists organizations_guard_identity on organizations;
create trigger organizations_guard_identity
  before update on organizations
  for each row execute function organizations_guard_identity();

-- ---------------------------------------------------------- pump_models ---
-- Catalogue is reference data: readable by every signed-in user.
drop policy if exists pump_models_read on pump_models;
create policy pump_models_read on pump_models
  for select using (auth.uid() is not null);

-- Admin manages the product-type catalogue. A type still used by any pump or
-- transfer cannot be deleted: the foreign keys refuse it.
drop policy if exists pump_models_admin_write on pump_models;
create policy pump_models_admin_write on pump_models
  for all using (app_org_role() = 'admin')
  with check (app_org_role() = 'admin');

-- ----------------------------------------------------------------- pumps ---
drop policy if exists pumps_read on pumps;
create policy pumps_read on pumps
  for select using (app_can_see_org(owner_org_id));

-- Only admin registers newly manufactured serials.
drop policy if exists pumps_insert on pumps;
create policy pumps_insert on pumps
  for insert with check (app_org_role() = 'admin');

-- No general UPDATE policy: ownership changes happen inside
-- create_transfer() and status changes through sell_pump().

-- ------------------------------------------------------------- transfers ---
-- Visible to either side of the movement.
drop policy if exists transfers_read on transfers;
create policy transfers_read on transfers
  for select using (app_can_see_org(from_org_id) or app_can_see_org(to_org_id));

-- No INSERT policy: transfers are written only by create_transfer() and
-- create_transfer_batch(), which move the pumps in the same step. A direct
-- insert could record a "replacement" that moved no stock and so clear what a
-- distributor owes its dealers.
drop policy if exists transfers_insert on transfers;

-- No UPDATE policy: a transfer is recorded already complete by
-- create_transfer(), and nothing ever revisits the row afterwards.
drop policy if exists transfers_update on transfers;

-- ---------------------------------------------- transfer-invoices storage ---
-- Object path is `{fromOrgId}/{toOrgId}/{filename}` (see
-- AppState._pickCompressAndUpload), so both sides of the movement can be
-- checked from the path alone — the file is uploaded *before*
-- create_transfer() runs, so there is no transfers row yet to join against.
-- RLS is already enabled on storage.objects by Supabase itself.
drop policy if exists transfer_invoices_insert on storage.objects;
create policy transfer_invoices_insert on storage.objects
  for insert with check (
    bucket_id = 'transfer-invoices'
    and (storage.foldername(name))[1] = app_org_id()
    and app_org_role() in ('admin', 'distributor')
  );

drop policy if exists transfer_invoices_read on storage.objects;
create policy transfer_invoices_read on storage.objects
  for select using (
    bucket_id = 'transfer-invoices'
    and (
      app_can_see_org((storage.foldername(name))[1])
      or app_can_see_org((storage.foldername(name))[2])
    )
  );

-- No update/delete policy — an uploaded invoice is never revisited, same
-- invariant as the transfers row it belongs to.

-- --------------------------------------------------- app-uploads storage ---
-- Sale invoice photos and faulty-unit photos: `{orgId}/{kind}/{file}`. Any
-- signed-in org writes under its own folder; anyone who can see that org can
-- read it (its distributor, admin).
drop policy if exists app_uploads_insert on storage.objects;
create policy app_uploads_insert on storage.objects
  for insert with check (
    bucket_id = 'app-uploads'
    and (storage.foldername(name))[1] = app_org_id()
  );

drop policy if exists app_uploads_read on storage.objects;
create policy app_uploads_read on storage.objects
  for select using (
    bucket_id = 'app-uploads'
    and app_can_see_org((storage.foldername(name))[1])
  );

-- ----------------------------------------------------------------- sales ---
drop policy if exists sales_read on sales;
create policy sales_read on sales
  for select using (app_can_see_org(dealer_org_id));

-- Intentionally no INSERT/UPDATE policy — sell_pump() is the only writer.

-- --------------------------------------------------------------- returns ---
drop policy if exists returns_read on returns;
create policy returns_read on returns
  for select using (
    app_can_see_org(dealer_org_id)
    or to_org_id = app_org_id()
    or app_org_role() = 'admin'
  );

-- No direct inserts: returns are written only by the security-definer
-- functions (return_faulty, replace_unit, raise_return). A direct insert
-- could claim any route and status and make Admin or a distributor "owe"
-- replacements for units that never came back.
drop policy if exists returns_insert on returns;

-- Only admin accepts or rejects.
drop policy if exists returns_update on returns;
create policy returns_update on returns
  for update using (app_org_role() = 'admin');

-- --------------------------------------------------------- notifications ---
drop policy if exists notifications_read on notifications;
create policy notifications_read on notifications
  for select using (
    (org_id is not null and app_can_see_org(org_id))
    or (audience is not null and audience = app_org_role())
  );

-- Marking your own notification read.
drop policy if exists notifications_update on notifications;
create policy notifications_update on notifications
  for update using (org_id = app_org_id() or audience = app_org_role());

alter table fcm_tokens         enable row level security;

-- ----------------------------------------------------------- fcm_tokens ---
drop policy if exists fcm_tokens_self on fcm_tokens;
create policy fcm_tokens_self on fcm_tokens
  for all using (user_id = auth.uid());

-- =============================================================================
-- Function grants
-- =============================================================================
grant execute on function app_org_id()               to authenticated;
grant execute on function app_org_role()             to authenticated;
grant execute on function app_can_see_org(text)      to authenticated;
grant execute on function sell_pump(text, text, text, int, text, text, text, text)
                                                     to authenticated;
grant execute on function create_transfer_batch(text, jsonb, text, text)
                                                     to authenticated;
grant execute on function return_faulty(text[], text, text)
                                                     to authenticated;
grant execute on function faulty_owed()              to authenticated;
grant execute on function faulty_pending()           to authenticated;
grant execute on function replacements_ready()        to authenticated;
grant execute on function serial_lookup(text)        to authenticated;
grant execute on function serial_history(text)       to authenticated;
grant execute on function stock_ranges(text)         to authenticated;
grant execute on function org_directory(org_type)    to authenticated;
grant execute on function dashboard_metrics()        to authenticated;
grant execute on function sales_by_month(int)        to authenticated;
grant execute on function create_transfer(text, text, text, text, text)
                                                     to authenticated;
grant execute on function replace_unit(text, text)   to authenticated;
grant execute on function raise_return(text, text, text)
                                                     to authenticated;
grant execute on function resolve_return(text, boolean)
                                                     to authenticated;
grant execute on function register_fcm_token(text)   to authenticated;
grant execute on function unregister_fcm_token(text) to authenticated;
-- Six arguments since onboarding started collecting an email; schema.sql drops
-- the old five-argument overload, which takes its grant with it.
grant execute on function create_organization(org_type, text, text, text, text, text)
                                                     to authenticated;

-- The id sequences are only advanced from inside those SECURITY DEFINER
-- functions, so clients need no direct grant on them.

-- Anonymous users get nothing; every screen behind login requires a session.
revoke all on all tables in schema public from anon;

-- Functions are executable by PUBLIC (which includes anon) unless revoked.
-- These read stock, sales and farmer details, so only signed-in users may
-- call them (the grants above still give them to `authenticated`).
revoke execute on function serial_lookup(text)   from public, anon;
revoke execute on function serial_history(text)  from public, anon;
revoke execute on function stock_ranges(text)    from public, anon;
revoke execute on function sales_by_month(int)   from public, anon;
revoke execute on function org_directory(org_type) from public, anon;
revoke execute on function dashboard_metrics()   from public, anon;
