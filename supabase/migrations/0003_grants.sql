-- Privilege grants for the API roles.
--
-- RLS policies (0001) decide *which rows* a caller may touch, but Postgres still
-- requires table/function-level GRANTs before RLS is even consulted. Without
-- these, every PostgREST request from the `authenticated` role fails with
-- "permission denied for table ...". Supabase's PostgREST connects as `anon`
-- (no session) or `authenticated` (logged-in), so both need access to the
-- public API surface; row visibility stays gated by the policies in 0001.

grant usage on schema public to anon, authenticated;

-- Tables + views. Reads/writes remain constrained by RLS.
grant select, insert, update, delete on all tables in schema public to authenticated;
grant select on all tables in schema public to anon;

-- RPCs (create_*, my_friends, sync_contacts, geofence helpers, …).
grant execute on all functions in schema public to anon, authenticated;

-- Apply the same defaults to objects created by future migrations.
alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public
  grant select on tables to anon;
alter default privileges in schema public
  grant execute on functions to anon, authenticated;
