-- Runs once, on first init of an empty data volume (mounted as an init script, same as the official
-- supabase docker setup). The supabase/postgres image already creates these roles; we only set passwords.
-- migrate.sh repeats this idempotently, so it also covers a pre-existing volume.
\set pgpass `echo "$POSTGRES_PASSWORD"`
ALTER USER authenticator WITH PASSWORD :'pgpass';
ALTER USER supabase_auth_admin WITH PASSWORD :'pgpass';
