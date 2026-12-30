# Jarz Kitchen: slim self-hosted backend

Replaces the hosted Supabase project for the Flutter app, on the shared Ubuntu server next to ERPNext.
Only what the app uses: Postgres, GoTrue (auth), PostgREST, edge functions. No Kong, Studio, Storage, Realtime.

## Architecture
```
Flutter app --https--> Traefik (existing, :443) --erp_frappe_network-->
   kitchen.orderjarz.com/auth/v1       -> jk-auth      (GoTrue :9999,   prefix stripped)
   kitchen.orderjarz.com/rest/v1       -> jk-rest      (PostgREST :3000, prefix stripped)
   kitchen.orderjarz.com/functions/v1  -> jk-functions (edge-runtime :9000, prefix stripped)
   kitchen.orderjarz.com/health        -> jk-auth /health (200 JSON, use for probes)
private network only (no host ports, not reachable from ERPNext or the internet):
   jk-db   (supabase/postgres 15)
   jk-gw   (nginx, internal): http://jk-gw:8000/auth/v1 and /rest/v1
```
Why `jk-gw`: the edge functions build `${SUPABASE_URL}/auth/v1/user` and `${SUPABASE_URL}/rest/v1/...` (see
`_shared/handler.ts`). Without Kong something must answer both paths on one origin. Calling the public hostname from
inside the server needs hairpin NAT (unreliable on a cloud VM), so a 16 MB nginx does the two-line routing on the
private network. Functions get `SUPABASE_URL=http://jk-gw:8000`.

`functions/main/index.ts` (from `selfhost/main/`) is the edge-runtime router: it verifies the JWT signature (HS256,
`JWT_SECRET`), then dispatches `/<function-name>` to `functions/<function-name>/index.ts`. Each function still
checks the user and household itself.

CORS: not added in Traefik, because GoTrue and PostgREST already send their own CORS headers and the edge functions
answer preflight themselves; a second layer would send duplicate `Access-Control-Allow-Origin` headers, which
browsers reject. The Android/iOS app does not use CORS. For a Flutter web build, test it first and only then add a
Traefik headers middleware if something is missing.

All containers are named `jk-*`, project `jarz-kitchen`, directory `/home/ubuntu/jarz-kitchen`, volumes
`jarz-kitchen_jk_pgdata` and `jarz-kitchen_jk_denocache`. Nothing touches ERPNext containers or volumes.

## Memory budget (hard limits, no swap assumed)
| container | limit |
|---|---|
| jk-db (shared_buffers 64MB, max_connections 40, work_mem 2MB) | 384 MB |
| jk-auth (GOMEMLIMIT 72MiB) | 96 MB |
| jk-rest | 96 MB |
| jk-functions (each function worker capped at 128 MB) | 320 MB |
| jk-gw | 16 MB |
| **total ceiling** | **912 MB** (idle use is far lower) |

## Deploy (from the Windows PC, Git Bash)
```bash
cd "/e/Abdelrahman Mamdouh/Claude/Diet/app/backend/selfhost"
HOST=ubuntu@13.36.132.13 KEY=/c/ERPNext/jarz_pos_mobile/ERPNext-stg.pem ./deploy.sh
```
It packs `selfhost` + `supabase/migrations` + `supabase/seed.sql` + `supabase/functions`, uploads, unpacks (keeps
`.env`, `backups/` and the pg volume), runs `bootstrap.sh` (no-op if `.env` exists), `docker compose -p jarz-kitchen
pull` and `up -d`, waits for health, runs `migrate.sh`, then prints `docker ps` and memory use. Safe to repeat.
First start downloads about 1.5 GB of images and the first function call downloads supabase-js (needs outbound internet).

`migrate.sh` waits for GoTrue to create the `auth` schema, then applies `0001`, `0002`, `0003`, `seed.sql` once each
(table `public._jk_migrations`), then `db/grants.sql`. `0003` is applied without its storage-bucket part when the
`storage` schema is absent (it is). The AI usage and spend-cap tables are kept. `seed.sql` creates the household and
the $10 monthly AI cap.

Check: `curl -s https://kitchen.orderjarz.com/health` and
`curl -s -H "apikey: <ANON_KEY>" -H "Authorization: Bearer <ANON_KEY>" https://kitchen.orderjarz.com/rest/v1/` (200).

## After the first deploy
1. Copy the printed `ANON_KEY` (also in server `.env`). In the app set URL `https://kitchen.orderjarz.com` and that key.
   Never put `SERVICE_ROLE_KEY` in the app.
2. Both people sign up in the app (email + password, no email confirmation).
3. Add them to the household (on the server):
```bash
cd /home/ubuntu/jarz-kitchen && set -a && . ./.env && set +a
docker exec -i -e PGPASSWORD="$POSTGRES_PASSWORD" jk-db psql -U supabase_admin -h localhost -d postgres <<'SQL'
insert into public.household_members (household_id, user_id, person)
select (select id from public.households limit 1), id, 'him' from auth.users where email = 'his@email.example';
insert into public.household_members (household_id, user_id, person)
select (select id from public.households limit 1), id, 'her' from auth.users where email = 'her@email.example';
SQL
```
4. Close sign-up (below).

## Web push reminders (Reem's iPhone, and anyone who opts in)
What it is: the web app (Settings > "Reminders on this device (web)") subscribes the browser to Web Push; the
`push-subscribe` function stores the subscription (`push_subscriptions`, migration `0005_push.sql`); a server cron
calls `send-reminders` every 10 minutes, which sends the reminders that are due in Africa/Cairo time and records each
in `push_sent` so nothing is sent twice. Kinds: `dinner_setout` 17:00, `thaw` 21:00, `breakfast` 21:00 (tomorrow's
night-before steps), `prep_start` 30 min before a prep session, `plan_week` Thursday 19:00. A reminder is sent when the
tick falls in the 15 minutes after its time. Texts are English or Egyptian Arabic per the device's stored language.

Deploy, in this order (nothing here runs by itself; each step is yours to run):
```bash
# 1. Ship code: functions, migration 0005, compose env, router, nginx, cron scripts. Safe to repeat.
cd "/e/Abdelrahman Mamdouh/Claude/Diet/app/backend/selfhost"
HOST=ubuntu@13.36.132.13 KEY=/c/ERPNext/jarz_pos_mobile/ERPNext-stg.pem ./deploy.sh
#    (migrate.sh applies 0005_push.sql once; until step 2 the push functions answer a "config" error.)

# 2. On the server: generate the VAPID key pair + CRON_SECRET into .env (only the keys that are missing), restart functions.
ssh -i /c/ERPNext/jarz_pos_mobile/ERPNext-stg.pem ubuntu@13.36.132.13
cd /home/ubuntu/jarz-kitchen
./gen_vapid.sh                                   # prints only the public key; .env stays chmod 600
#    optional: edit VAPID_SUBJECT in .env to mailto:you@example.com (default is https://erp.orderjarz.com/kitchen/)
docker compose -p jarz-kitchen up -d jk-functions

# 3. Cron (two crontab lines for the ubuntu user, reminders + nightly backup, idempotent):
./install_cron.sh

# 4. Web build: push to GitHub as usual so CI builds web, then publish it (ships push_sw.js, manifest, index.html):
HOST=ubuntu@13.36.132.13 KEY=/c/ERPNext/jarz_pos_mobile/ERPNext-stg.pem ./deploy_web.sh
```
Check it (on the server): dry run shows what would be sent now without sending anything (override the clock with `now`):
```bash
cd /home/ubuntu/jarz-kitchen && set -a && . ./.env && set +a
docker exec jk-gw wget -q -O - --post-data='' --header "Authorization: Bearer $ANON_KEY" --header "x-cron-secret: $CRON_SECRET" \
  "http://jk-functions:9000/send-reminders?dry=1&now=2026-12-11T15:00:00Z"
tail -n 5 cron/send_reminders.log                # one line per tick once cron runs
```
Reem's phone: iOS 16.4+, open https://erp.orderjarz.com/kitchen/ in Safari, Share > Add to Home Screen, open the app from
the Home Screen icon (web push only works from there on iPhone), sign in, Settings > "Reminders on this device (web)" >
Enable reminders > allow notifications > "Send a test".

Rotating or losing the VAPID key: delete the two `VAPID_*` lines from `.env`, run `./gen_vapid.sh`, restart `jk-functions`;
every device must tap Disable, then Enable again. Remove the cron: `crontab -l | grep -v jk-send-reminders | crontab -`.
Dead subscriptions (HTTP 404/410 from the push service) are deleted automatically; other errors are counted in `failures`
(deleted at 20 in a row).

## Close sign-up (DISABLE_SIGNUP)
On the server edit `/home/ubuntu/jarz-kitchen/.env`: `DISABLE_SIGNUP=true`, then
`cd /home/ubuntu/jarz-kitchen && docker compose -p jarz-kitchen up -d jk-auth`.

## Anthropic key (owner, by hand)
On the server edit `.env`: set `ANTHROPIC_API_KEY`, `CLAUDE_PRICE_IN_PER_MTOK` and `CLAUDE_PRICE_OUT_PER_MTOK` (the
spend cap needs the prices; the functions refuse to run without them), then
`cd /home/ubuntu/jarz-kitchen && docker compose -p jarz-kitchen up -d jk-functions`. The key never goes through the PC or deploy.sh.

## Backups
`/home/ubuntu/jarz-kitchen/backup.sh` writes gzip dumps of schema `public` and of `auth.users`/`auth.identities` to
`backups/`, keeping the newest 14 of each. Cron (not installed automatically):
`(crontab -l; echo '15 3 * * * /home/ubuntu/jarz-kitchen/backup.sh >> /home/ubuntu/jarz-kitchen/backups/backup.log 2>&1') | crontab -`

## Remove the whole stack
```bash
cd /home/ubuntu/jarz-kitchen
docker compose -p jarz-kitchen down -v     # stops jk-* and DELETES the database volume. Take a backup first.
cd .. && rm -rf jarz-kitchen
```
Only the `jarz-kitchen` project is affected; the external network `erp_frappe_network` is never created or removed.

## Pinned images
`supabase/postgres:15.8.1.135`, `supabase/gotrue:v2.199.0`, `postgrest/postgrest:v14.18`,
`supabase/edge-runtime:v1.79.2`, `nginx:1.27.5-alpine`.

## Backups

`install_cron.sh` runs `backup.sh` every night at 03:15 UTC. It keeps the newest 14 `jk_public_*` (app data) and
`jk_auth_*` (logins) dumps in `/home/ubuntu/jarz-kitchen/backups/`; each night adds a line to `backups/backup.log`
("done" or "FAILED"). The dumps live on the same server as the database, and dish photos (`media/`) are not in them.

Restore order on an empty Supabase database (tested 30 Dec 2026 in a throwaway container, every row count matched):
start the stack once so jk-auth creates the `auth` tables, load `jk_auth_*`, then `jk_public_*`
(`zcat FILE | docker exec -i jk-db psql -U supabase_admin -h localhost -d postgres`). `schema "public" already exists`
is harmless. The dumps carry no grants (`--no-privileges`): run `db/grants.sql` and the grants in the migrations afterwards (this step was not part of the test).
