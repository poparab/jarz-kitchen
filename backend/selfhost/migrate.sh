#!/usr/bin/env bash
# Runs ON THE SERVER, after `docker compose up -d`. Applies migrations/0*.sql then seed.sql exactly once each,
# tracked in public._jk_migrations. Re-runs are no-ops. Needs the jk-db container.
set -euo pipefail
cd "$(dirname "$0")"

set -a; . ./.env; set +a
# PSQL reads SQL from stdin (needs -i). q runs one query and never touches stdin
# (deploy.sh pipes the whole remote script through stdin, so nothing here may swallow it).
PSQL=(docker exec -i -e PGPASSWORD="$POSTGRES_PASSWORD" jk-db psql -U supabase_admin -h localhost -d postgres -v ON_ERROR_STOP=1 -q)
q() { docker exec -e PGPASSWORD="$POSTGRES_PASSWORD" jk-db psql -U supabase_admin -h localhost -d postgres -v ON_ERROR_STOP=1 -tAqc "$1" </dev/null; }

echo "migrate: waiting for postgres..."
for i in $(seq 1 60); do
  docker exec jk-db pg_isready -U postgres -h localhost >/dev/null 2>&1 </dev/null && break
  sleep 3
  [ "$i" = 60 ] && { echo "postgres not ready"; exit 1; }
done

# Make sure service-role passwords match .env (idempotent; also covers a volume created before roles.sql existed).
"${PSQL[@]}" -v pgpass="$POSTGRES_PASSWORD" <<'SQL'
ALTER USER authenticator WITH PASSWORD :'pgpass';
ALTER USER supabase_auth_admin WITH PASSWORD :'pgpass';
SQL

echo "migrate: waiting for GoTrue to create the auth schema..."
ok=0
for i in $(seq 1 60); do
  n=$(q "select (to_regclass('auth.users') is not null)::int + (to_regclass('auth.schema_migrations') is not null)::int" 2>/dev/null || echo 0)
  h=$(docker inspect -f '{{.State.Health.Status}}' jk-auth 2>/dev/null || echo none)
  if [ "$n" = 2 ] && [ "$h" = healthy ]; then ok=1; break; fi
  sleep 3
done
[ "$ok" = 1 ] || { echo "migrate: GoTrue auth schema not ready after 180 s (check: docker logs jk-auth)"; exit 1; }

# auth.uid() is created by the supabase/postgres image or GoTrue; add the standard definition only if missing.
"${PSQL[@]}" <<'SQL'
do $$
begin
  if to_regprocedure('auth.uid()') is null then
    execute $f$
      create function auth.uid() returns uuid language sql stable as $b$
        select coalesce(
          nullif(current_setting('request.jwt.claim.sub', true), ''),
          (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')
        )::uuid
      $b$ $f$;
    grant execute on function auth.uid() to anon, authenticated, service_role;
  end if;
end $$;
create table if not exists public._jk_migrations (
  name text primary key,
  applied_at timestamptz not null default now()
);
SQL

apply() {  # apply <name> <command that prints the sql>
  local name="$1"; shift
  local applied
  applied=$(q "select 1 from public._jk_migrations where name = '$name'")
  if [ "$applied" = 1 ]; then echo "migrate: $name already applied"; return 0; fi
  echo "migrate: applying $name"
  { "$@"; printf "\ninsert into public._jk_migrations(name) values ('%s');\n" "$name"; } | "${PSQL[@]}" --single-transaction
}

# 0003 holds a storage-bucket part (storage-api is not deployed here) and the AI tables.
# When there is no `storage` schema, only the part from the "-- AI usage log." marker on is applied.
sql_0003() {
  local f="$1"
  local has
  has=$(q "select count(*) from information_schema.columns where table_schema='storage' and table_name='buckets' and column_name='public'")
  if [ "$has" = 1 ]; then cat "$f"; return; fi
  grep -q '^-- AI usage log' "$f" || { echo "migrate: marker '-- AI usage log' missing in $f" >&2; return 1; }
  echo "migrate: storage-api tables absent, skipping the storage part of $(basename "$f")" >&2
  sed -n '/^-- AI usage log/,$p' "$f"
}

shopt -s nullglob
for f in migrations/0*.sql; do
  name=$(basename "$f")
  case "$name" in
    0003_*) apply "$name" sql_0003 "$f" ;;
    *)      apply "$name" cat "$f" ;;
  esac
done
[ -f migrations/seed.sql ] && apply seed.sql cat migrations/seed.sql

echo "migrate: applying grants"
"${PSQL[@]}" -f - < db/grants.sql
q "notify pgrst, 'reload schema'"
echo "migrate: done"
