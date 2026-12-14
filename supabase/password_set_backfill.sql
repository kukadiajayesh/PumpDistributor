-- One-off. Run once, after applying the new org_directory from schema.sql.
--
-- org_directory now reads `password_set` from the user's metadata, which the
-- app's set-password step stamps when a password is actually saved. Accounts
-- created before that existed have no stamp, so without this they would all
-- show "Resend password link" again. This marks every account that has ever
-- signed in as having a password — the old rule — and nothing else.
--
-- Do NOT re-run it later: by then "has signed in" includes people who opened
-- the link but never chose a password, and this would mark them as done.
update auth.users
   set raw_user_meta_data =
         coalesce(raw_user_meta_data, '{}'::jsonb) || '{"password_set": true}'::jsonb
 where last_sign_in_at is not null;
