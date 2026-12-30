#!/usr/bin/env bash
# Runs ON THE SERVER as the ubuntu user. Idempotent: installs (or refreshes) exactly two crontab lines:
#   cron/send_reminders.sh every 10 minutes   (remove with:  crontab -l | grep -v jk-send-reminders | crontab -)
#   backup.sh nightly at 03:15 UTC            (remove with:  crontab -l | grep -v jk-backup | crontab -)
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
chmod +x "$DIR/cron/send_reminders.sh" "$DIR/backup.sh"
mkdir -p "$DIR/backups"
REMIND="*/10 * * * * flock -n /tmp/jk-send-reminders.lock $DIR/cron/send_reminders.sh >> $DIR/cron/send_reminders.log 2>&1 # jk-send-reminders"
BACKUP="15 3 * * * flock -n /tmp/jk-backup.lock $DIR/backup.sh >> $DIR/backups/backup.log 2>&1 # jk-backup"
{ crontab -l 2>/dev/null | grep -v -e 'jk-send-reminders' -e 'jk-backup' || true; echo "$REMIND"; echo "$BACKUP"; } | crontab -
echo "install_cron: installed:"
crontab -l | grep -e 'jk-send-reminders' -e 'jk-backup'
