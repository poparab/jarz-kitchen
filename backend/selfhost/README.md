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
