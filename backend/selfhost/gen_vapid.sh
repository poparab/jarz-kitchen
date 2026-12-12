#!/usr/bin/env bash
# Runs ON THE SERVER (from /home/ubuntu/jarz-kitchen). Idempotent: appends the web-push settings to .env only for
# the keys that are missing, so re-running never rotates a key (rotating invalidates every subscription).
#   VAPID_PUBLIC_KEY / VAPID_PRIVATE_KEY  base64url P-256 key pair (same format as `web-push generate-vapid-keys`)
#   VAPID_SUBJECT                          contact claim sent to the push services (mailto: or https: URL)
#   CRON_SECRET                            shared secret the cron job sends to the send-reminders function
# Override the target with ENV_FILE=/path/.env. Needs openssl. Prints only the public key, never the private one.
set -euo pipefail
cd "$(dirname "$0")"
ENV_FILE="${ENV_FILE:-./.env}"
[ -f "$ENV_FILE" ] || { echo "gen_vapid: $ENV_FILE not found (run bootstrap.sh / deploy.sh first)"; exit 1; }
command -v openssl >/dev/null || { echo "gen_vapid: openssl is required"; exit 1; }

has() { grep -q "^$1=." "$ENV_FILE"; }
b64u() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }
[ -n "$(tail -c1 "$ENV_FILE")" ] && echo >> "$ENV_FILE"   # make sure the file ends with a newline

if has VAPID_PUBLIC_KEY && has VAPID_PRIVATE_KEY; then
  echo "gen_vapid: VAPID keys already in $ENV_FILE, keeping them."
else
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  openssl ecparam -name prime256v1 -genkey -noout -out "$tmp/k.pem" 2>/dev/null
  # DER ECPrivateKey: 30 77 | 02 01 01 | 04 20 <32-byte scalar> ... -> scalar starts at byte 8 (1-based 8).
  priv="$(openssl ec -in "$tmp/k.pem" -outform DER 2>/dev/null | tail -c +8 | head -c 32 | b64u)"
  # SubjectPublicKeyInfo DER ends with the 65-byte uncompressed point.
  pub="$(openssl ec -in "$tmp/k.pem" -pubout -outform DER 2>/dev/null | tail -c 65 | b64u)"
  [ "${#priv}" = 43 ] && [ "${#pub}" = 87 ] || { echo "gen_vapid: unexpected key length (priv ${#priv}, pub ${#pub})"; exit 1; }
  # Drop half-set leftovers, then write both.
  sed -i '/^VAPID_PUBLIC_KEY=/d;/^VAPID_PRIVATE_KEY=/d' "$ENV_FILE"
  { echo "VAPID_PUBLIC_KEY=$pub"; echo "VAPID_PRIVATE_KEY=$priv"; } >> "$ENV_FILE"
  echo "gen_vapid: generated a VAPID key pair. Public key: $pub"
fi

if has VAPID_SUBJECT; then echo "gen_vapid: VAPID_SUBJECT already set."; else
  sed -i '/^VAPID_SUBJECT=/d' "$ENV_FILE"
  echo "VAPID_SUBJECT=${VAPID_SUBJECT:-https://erp.orderjarz.com/kitchen/}" >> "$ENV_FILE"
  echo "gen_vapid: set VAPID_SUBJECT (edit .env to use a mailto:you@example.com instead if you prefer)."
fi
if has CRON_SECRET; then echo "gen_vapid: CRON_SECRET already set."; else
  sed -i '/^CRON_SECRET=/d' "$ENV_FILE"
  echo "CRON_SECRET=$(openssl rand -hex 24)" >> "$ENV_FILE"
  echo "gen_vapid: generated CRON_SECRET."
fi
chmod 600 "$ENV_FILE"
echo "gen_vapid: done. Apply with: docker compose -p jarz-kitchen up -d jk-functions"
