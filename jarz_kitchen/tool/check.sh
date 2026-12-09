#!/bin/bash
# Usage: bash tool/check.sh analyze <paths...>   |   bash tool/check.sh test <paths...>
# Takes a machine-wide lock so only one heavy Dart job runs at a time (RAM is tight).
cd "$(dirname "$0")/.."
LOCK="/c/Users/Abdo/AppData/Local/Temp/jarz_dart.lock"
waited=0
until mkdir "$LOCK" 2>/dev/null; do
  # break a stale lock older than 15 minutes
  if [ -d "$LOCK" ] && [ $(( $(date +%s) - $(stat -c %Y "$LOCK") )) -gt 900 ]; then rmdir "$LOCK" 2>/dev/null; continue; fi
  sleep 5; waited=$((waited+5))
  [ $waited -ge 2400 ] && { echo "Gave up waiting for the Dart lock after 40 min"; exit 3; }
done
trap 'rmdir "$LOCK" 2>/dev/null' EXIT
[ $waited -gt 0 ] && echo "(waited ${waited}s for lock)"
cmd="$1"; shift
case "$cmd" in
  analyze) flutter analyze --no-pub "$@" 2>&1 | grep -vE "^\s+info - " | tail -40 ;;
  test)    flutter test --no-pub "$@" 2>&1 | tail -40 ;;
  web)     flutter build web --no-pub --release "$@" 2>&1 | tail -15 ;;
  apk)     flutter build apk --no-pub "$@" 2>&1 | tail -30 ;;
  *) echo "unknown command $cmd"; exit 2 ;;
esac
