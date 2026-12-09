-- Idempotent. migrate.sh runs it after every migration pass.
-- RLS (0002) does the real access control; these are the table privileges PostgREST roles need.
grant usage on schema public to anon, authenticated, service_role;

-- Signed-in users and the edge functions (service_role) get table rights; RLS policies decide rows.
grant all on all tables in schema public to authenticated, service_role;
grant all on all sequences in schema public to authenticated, service_role;
grant execute on all functions in schema public to authenticated, service_role;

-- anon (no login) must not read or write anything in public.
revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
revoke execute on all functions in schema public from anon;

-- Same defaults for tables created by future migrations.
alter default privileges for role supabase_admin in schema public
  grant all on tables to authenticated, service_role;
alter default privileges for role supabase_admin in schema public
  grant all on sequences to authenticated, service_role;
alter default privileges for role supabase_admin in schema public
  revoke all on tables from anon;
alter default privileges for role supabase_admin in schema public
  revoke all on sequences from anon;

-- Migration bookkeeping is invisible to the API.
alter table public._jk_migrations enable row level security;
revoke all on public._jk_migrations from anon, authenticated, service_role;
