#!/usr/bin/env bash
# Runs ON THE SERVER. Dumps the app schema (public) and the login tables (auth.users, auth.identities)
# to /home/ubuntu/jarz-kitchen/backups/, keeping the newest 14 of each kind.
# Nightly 03:15 UTC from cron, installed by install_cron.sh; log in backups/backup.log.
# A dump is written to a .part file and only gets its real name once it is complete, so a failed night
# never counts as one of the 14 and never pushes out a good one.
set -euo pipefail
cd "$(dirname "$0")"
set -a; . ./.env; set +a
umask 077
mkdir -p backups
ts=$(date -u +%Y%m%dT%H%M%SZ)
trap 'rc=$?; rm -f -- "backups/jk_public_$ts.sql.gz.part" "backups/jk_auth_$ts.sql.gz.part"; [ $rc = 0 ] || echo "backup: $ts FAILED (exit $rc)"' EXIT
PG=(docker exec -e PGPASSWORD="$POSTGRES_PASSWORD" jk-db pg_dump -U supabase_admin -h localhost -d postgres)

dump() { # dump <kind> <pg_dump args...>
  local f="backups/$1_$ts.sql.gz"; shift
  "${PG[@]}" "$@" | gzip -9 > "$f.part"
  gzip -t "$f.part"
  [ "$(zcat "$f.part" | tail -n 10 | grep -c 'PostgreSQL database dump complete')" = 1 ] || { echo "backup: $f is incomplete"; return 1; }
  mv -- "$f.part" "$f"
}
dump jk_public -n public --no-owner --no-privileges
dump jk_auth --data-only --no-owner -t auth.users -t auth.identities

for kind in jk_public_ jk_auth_; do
  ls -1t backups/${kind}*.sql.gz 2>/dev/null | tail -n +15 | xargs -r rm -f --
done
echo "backup: $ts done ($(ls backups/jk_public_*.sql.gz | wc -l) public dumps kept)"
