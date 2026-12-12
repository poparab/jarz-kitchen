#!/usr/bin/env bash
# Runs ON THE SERVER from cron every 10 minutes (installed by install_cron.sh). Calls the send-reminders edge
# function through the private network (jk-gw -> jk-functions), so no public hostname or hairpin NAT is involved.
# The function checks x-cron-secret; the Bearer anon key only satisfies the edge router's JWT check.
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a
: "${CRON_SECRET:?CRON_SECRET missing in .env (run gen_vapid.sh)}"
: "${ANON_KEY:?ANON_KEY missing in .env}"
# keep the log small
LOG="$(dirname "$0")/send_reminders.log"
[ -f "$LOG" ] && [ "$(stat -c %s "$LOG")" -gt 1000000 ] && tail -n 200 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG" || true
out="$(docker exec jk-gw wget -q -T 100 -O - --post-data='' \
  --header "Authorization: Bearer $ANON_KEY" --header "x-cron-secret: $CRON_SECRET" \
  "http://jk-functions:9000/send-reminders${QUERY:-}" 2>&1)" || { echo "$(date -u +%FT%TZ) FAILED: ${out:0:300}"; exit 1; }
echo "$(date -u +%FT%TZ) ${out:0:600}"
