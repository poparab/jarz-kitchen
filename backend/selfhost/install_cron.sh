#!/usr/bin/env bash
# Runs ON THE SERVER as the ubuntu user. Idempotent: installs (or refreshes) exactly one crontab line that calls
# cron/send_reminders.sh every 10 minutes. Remove with:  crontab -l | grep -v jk-send-reminders | crontab -
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
chmod +x "$DIR/cron/send_reminders.sh"
LINE="*/10 * * * * flock -n /tmp/jk-send-reminders.lock $DIR/cron/send_reminders.sh >> $DIR/cron/send_reminders.log 2>&1 # jk-send-reminders"
{ crontab -l 2>/dev/null | grep -v 'jk-send-reminders' || true; echo "$LINE"; } | crontab -
echo "install_cron: installed:"
crontab -l | grep 'jk-send-reminders'
