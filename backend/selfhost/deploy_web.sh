#!/usr/bin/env bash
# Publish the Flutter web build from GitHub Actions to <host>/kitchen/ (no local build).
# Usage: HOST=ubuntu@13.36.132.13 KEY=/c/ERPNext/jarz_pos_mobile/ERPNext-stg.pem ./deploy_web.sh [RUN_ID]
# With no RUN_ID it takes the newest successful "Android build + Firebase" run that has a web artifact.
set -euo pipefail
REPO=poparab/jarz-kitchen
HOST=${HOST:?set HOST=ubuntu@<ip>}
KEY=${KEY:?set KEY=<path to ssh key>}
SSH=(ssh -q -o StrictHostKeyChecking=no -o ConnectTimeout=20 -i "$KEY")
SCP=(scp -q -o StrictHostKeyChecking=no -o ConnectTimeout=20 -i "$KEY")
RUN=${1:-$(gh run list -R "$REPO" -w android.yml -s success -L 10 --json databaseId --jq '.[].databaseId' | while read -r id; do
  if gh api "repos/$REPO/actions/runs/$id/artifacts" --jq '.artifacts[].name' | grep -qx jarz-kitchen-web; then echo "$id"; break; fi; done)}
[ -n "$RUN" ] || { echo "deploy_web: no successful run with a jarz-kitchen-web artifact" >&2; exit 1; }
STAGE=$(mktemp -d); trap 'rm -rf "$STAGE"' EXIT
gh run download "$RUN" -R "$REPO" -n jarz-kitchen-web -D "$STAGE/web"
[ -f "$STAGE/web/index.html" ] || { echo "deploy_web: artifact has no index.html" >&2; exit 1; }
grep -q '<base href="/kitchen/">' "$STAGE/web/index.html" || { echo "deploy_web: index.html base href is not /kitchen/" >&2; exit 1; }
REL="r$RUN-$(date +%Y%m%d%H%M%S)"
tar -C "$STAGE/web" -czf "$STAGE/web.tgz" .
"${SCP[@]}" "$STAGE/web.tgz" "$HOST:/tmp/jk-web.tgz"
"${SSH[@]}" "$HOST" "set -e; cd /home/ubuntu/jarz-kitchen; mkdir -p webroot/$REL; tar -C webroot/$REL -xzf /tmp/jk-web.tgz; rm -f /tmp/jk-web.tgz; \
  ln -sfn $REL webroot/current.new && mv -T webroot/current.new webroot/current; \
  ls -1dt webroot/r* | tail -n +4 | xargs -r rm -rf; echo live: \$(readlink webroot/current)"
echo "deploy_web: run $RUN is live at https://erp.orderjarz.com/kitchen/"
