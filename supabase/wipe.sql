-- =============================================================================
-- Pump Warranty App — wipe everything (pre-launch only)
-- =============================================================================
-- Empties every app table and deletes every login, so seed.sql can start from
-- nothing. Irreversible: never run this against a database with real data.
--
-- Run seed.sql straight after it to put back the demo data and the three
-- `pump1234` demo accounts.
--
-- Uploaded files in Storage are not touched.
-- =============================================================================

begin;

truncate
  fcm_tokens, notifications, returns, sales, transfers, pumps, pump_models,
  profiles, organizations
restart identity cascade;

-- Identities, sessions and refresh tokens cascade from auth.users.
delete from auth.users;

commit;
