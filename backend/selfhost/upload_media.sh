#!/usr/bin/env bash
# Upload app/media/{dishes,exercises} to <server>/home/ubuntu/jarz-kitchen/webroot/media in 16 parallel streams.
# Skips files already on the server with the same size. Usage: HOST=ubuntu@<ip> KEY=<pem> ./upload_media.sh
set -euo pipefail
HOST=${HOST:?}; KEY=${KEY:?}
SRC="$(cd "$(dirname "$0")/../../media" && pwd)"
DEST=/home/ubuntu/jarz-kitchen/webroot/media
SSHO=(-q -o StrictHostKeyChecking=no -o ConnectTimeout=20 -i "$KEY")
ssh "${SSHO[@]}" "$HOST" "mkdir -p $DEST/dishes $DEST/exercises"
REMOTE=$(ssh "${SSHO[@]}" "$HOST" "cd $DEST && find . -type f -printf '%s %P\n'")
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
( cd "$SRC" && find $(ls -d dishes exercises 2>/dev/null) -type f \( -name '*.webp' -o -name '*.gif' -o -name '*.txt' -o -name '*.json' \) -printf '%s %p\n' ) | sort > "$WORK/local"
printf '%s\n' "$REMOTE" | sort > "$WORK/remote"
comm -23 "$WORK/local" "$WORK/remote" | cut -d' ' -f2- > "$WORK/todo"
N=$(wc -l < "$WORK/todo"); echo "upload_media: $N file(s) to send"
[ "$N" -gt 0 ] || exit 0
split -n r/16 "$WORK/todo" "$WORK/part."
i=0; pids=()
for part in "$WORK"/part.*; do
  [ -s "$part" ] || continue
  (
    cd "$SRC"
    for attempt in 1 2 3 4; do
      if tar -cf - -T "$part" | ssh "${SSHO[@]}" "$HOST" "tar -C $DEST -xf -"; then exit 0; fi
      sleep $((attempt * 2))
    done
    echo "upload_media: stream $(basename "$part") failed" >&2; exit 1
  ) &
  pids+=($!); i=$((i+1)); sleep 0.7
done
fail=0; for p in "${pids[@]}"; do wait "$p" || fail=1; done
[ $fail = 0 ] || { echo "upload_media: some streams failed; re-run to send the rest" >&2; exit 1; }
LEFT=$(ssh "${SSHO[@]}" "$HOST" "cd $DEST && find . -type f -printf '%s %P\n'" | sort | comm -13 - "$WORK/local" | wc -l)
echo "upload_media: done with $i streams; files still differing: $LEFT"
