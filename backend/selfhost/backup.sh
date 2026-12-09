#!/usr/bin/env bash
# Runs ON THE SERVER. Dumps the app schema (public) and the login tables (auth.users, auth.identities)
# to /home/ubuntu/jarz-kitchen/backups/, keeping the newest 14 of each kind.
# Cron (not installed by us), nightly 03:15:
#   (crontab -l; echo '15 3 * * * /home/ubuntu/jarz-kitchen/backup.sh >> /home/ubuntu/jarz-kitchen/backups/backup.log 2>&1') | crontab -
set -euo pipefail
cd "$(dirname "$0")"
set -a; . ./.env; set +a
mkdir -p backups
ts=$(date -u +%Y%m%dT%H%M%SZ)
PG=(docker exec -e PGPASSWORD="$POSTGRES_PASSWORD" jk-db pg_dump -U supabase_admin -h localhost -d postgres)

"${PG[@]}" -n public --no-owner --no-privileges | gzip -9 > "backups/jk_public_$ts.sql.gz"
"${PG[@]}" --data-only --no-owner -t auth.users -t auth.identities | gzip -9 > "backups/jk_auth_$ts.sql.gz"
chmod 600 backups/*.gz

for kind in jk_public_ jk_auth_; do
  ls -1t backups/${kind}*.sql.gz 2>/dev/null | tail -n +15 | xargs -r rm -f --
done
echo "backup: $ts done ($(ls backups/jk_public_*.sql.gz | wc -l) public dumps kept)"
