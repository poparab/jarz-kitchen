#!/usr/bin/env bash
# Run from the Windows PC in Git Bash:
#   HOST=ubuntu@13.36.132.13 KEY=/c/ERPNext/jarz_pos_mobile/ERPNext-stg.pem ./deploy.sh
#   (or:  ./deploy.sh ubuntu@13.36.132.13 /c/ERPNext/jarz_pos_mobile/ERPNext-stg.pem)
# Idempotent. Only touches /home/ubuntu/jarz-kitchen and the compose project "jarz-kitchen". Never runs `down`.
set -euo pipefail

HOST="${1:-${HOST:-}}"
KEY="${2:-${KEY:-}}"
[ -n "$HOST" ] && [ -n "$KEY" ] || { echo "usage: HOST=user@ip KEY=/path/key.pem $0   (or: $0 user@ip /path/key.pem)"; exit 2; }
REMOTE_DIR=/home/ubuntu/jarz-kitchen
SSH_OPTS=(-q -o StrictHostKeyChecking=no -o ConnectTimeout=20 -i "$KEY")

HERE="$(cd "$(dirname "$0")" && pwd)"          # .../backend/selfhost
BACKEND="$(cd "$HERE/.." && pwd)"              # .../backend
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

echo "deploy: packing"
mkdir -p "$STAGE/pkg"
# selfhost files (no local .env, no local backups)
tar -C "$HERE" --exclude='./.env' --exclude='./backups' -cf - . | tar -C "$STAGE/pkg" -xf -
cp -r "$BACKEND/supabase/migrations" "$STAGE/pkg/migrations"
cp "$BACKEND/supabase/seed.sql" "$STAGE/pkg/migrations/seed.sql"
cp -r "$BACKEND/supabase/functions" "$STAGE/pkg/functions"
rm -rf "$STAGE/pkg/functions/main"
cp -r "$HERE/main" "$STAGE/pkg/functions/main"     # edge-runtime router lives inside the functions dir
rm -rf "$STAGE/pkg/main"
# Windows line endings would break bash and sql on the server.
find "$STAGE/pkg" -type f \( -name '*.sh' -o -name '*.sql' -o -name '*.yml' -o -name '*.conf' -o -name '*.ts' \) \
  -exec sed -i 's/\r$//' {} +
chmod +x "$STAGE/pkg/"*.sh "$STAGE/pkg/cron/"*.sh
tar -C "$STAGE/pkg" -czf "$STAGE/jk.tgz" .

echo "deploy: uploading to $HOST"
scp -q -o StrictHostKeyChecking=no -o ConnectTimeout=20 -i "$KEY" "$STAGE/jk.tgz" "$HOST:/tmp/jk-deploy.tgz"

echo "deploy: unpacking, bootstrap, compose up, migrate"
ssh "${SSH_OPTS[@]}" "$HOST" "REMOTE_DIR=$REMOTE_DIR bash -s" <<'REMOTE'
set -euo pipefail
mkdir -p "$REMOTE_DIR"
cd "$REMOTE_DIR"
# Replace code only. .env, backups/ and the docker volumes stay untouched.
rm -rf functions migrations db gateway main
tar xzf /tmp/jk-deploy.tgz
rm -f /tmp/jk-deploy.tgz
chmod +x ./*.sh cron/*.sh

./bootstrap.sh </dev/null
# Web root: keep the live build; seed a placeholder page on first deploy.
if [ ! -e webroot/current ]; then mkdir -p webroot/placeholder && echo '<!doctype html><title>Jarz Kitchen</title><p>Web app not deployed yet.</p>' > webroot/placeholder/index.html && ln -sfn placeholder webroot/current; fi

docker compose -p jarz-kitchen pull </dev/null
docker compose -p jarz-kitchen up -d </dev/null
# nginx.conf is a single-file bind mount: a new file needs a container restart to be seen.
docker restart jk-web >/dev/null 2>&1 || true
# functions/ and gateway/ were replaced above: their containers still hold the deleted folders until they restart
# (every edge function answered 500 after the 30 Dec 2026 deploy).
docker restart jk-functions jk-gw >/dev/null

echo "deploy: waiting for health..."
for i in $(seq 1 60); do
  bad=0
  for c in jk-db jk-auth jk-rest jk-functions; do
    s=$(docker inspect -f '{{.State.Health.Status}}' "$c" 2>/dev/null || echo none)
    [ "$s" = healthy ] || bad=1
  done
  [ "$bad" = 0 ] && break
  sleep 5
  if [ "$i" = 60 ]; then echo "deploy: some containers are not healthy after 5 min"; fi
done

./migrate.sh </dev/null

echo
docker ps --filter name=jk- --format 'table {{.Names}}\t{{.Status}}\t{{.Image}}'
echo
docker stats --no-stream --format 'table {{.Name}}\t{{.MemUsage}}\t{{.MemPerc}}' $(docker ps --filter name=jk- -q)
echo
free -m
REMOTE

echo "deploy: finished. Probe: curl -s https://erp.orderjarz.com/kitchen/health"
