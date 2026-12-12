# Jarz Kitchen backend (Supabase)

One Postgres database, two logins (him, her), private photo storage and four AI functions.
Everything is optional for the app to run: the app works offline and syncs when this exists.
Free plan note: a free Supabase project is **paused after 7 days without activity**. Opening the
app and syncing counts as activity; if it ever pauses, press "Restore project" in the dashboard (data is kept).

## 1. Create the project (about 5 minutes)
1. Go to https://supabase.com, sign in, **New project**. Name `jarz-kitchen`, pick a region close to Egypt
   (e.g. Frankfurt), set and save a database password.
2. Wait until it says the project is ready.

## 2. Create the database (SQL editor, no CLI needed)
Dashboard > **SQL Editor** > **New query**. For each file below, open it in Notepad, copy everything,
paste, press **Run**, and wait for "Success". Run them **in this order**:
1. `supabase/migrations/0001_schema.sql`
2. `supabase/migrations/0002_rls.sql`
3. `supabase/migrations/0003_storage_ai.sql`
4. `supabase/seed.sql` (creates the household; the last result shows its `id`, copy it)

## 3. Create the two users
Dashboard > **Authentication > Users > Add user > Create new user**: enter his email + password, tick
"Auto Confirm User"; repeat for her. (Authentication > Sign In / Providers: you can switch "Allow new users to
sign up" off so nobody else can register.)

## 4. Add them to the household
SQL Editor, new query (use the "by email" form in `seed.sql`):
```sql
insert into public.household_members (household_id, user_id, person)
select '<HOUSEHOLD_ID>', id, 'him' from auth.users where email = 'his@email.example';
insert into public.household_members (household_id, user_id, person)
select '<HOUSEHOLD_ID>', id, 'her' from auth.users where email = 'her@email.example';
```
Check: `select * from public.household_members;` shows two rows.

## 5. AI secrets
You need an Anthropic API key (https://console.anthropic.com > API keys). Create a copy of `.env.example`
named `supabase/.env.secrets` and fill in:
- `ANTHROPIC_API_KEY`
- `CLAUDE_MODEL` (default `claude-sonnet-5-5`)
- `CLAUDE_PRICE_IN_PER_MTOK` / `CLAUDE_PRICE_OUT_PER_MTOK`: USD per million input/output tokens for that model
  (from the Anthropic pricing page). **Required**: the monthly cap is computed from these; the functions refuse to
  run without them.
- Optional `GEMINI_API_KEY`, `GEMINI_MODEL`, `GEMINI_PRICE_*` (not used by default).

The monthly spend cap is $10 per household (table `ai_settings`, column `monthly_cap_usd`; change it in
Table editor). When reached, the functions answer HTTP 402 and the app shows the message.

## 6. Deploy the functions (needs Node.js, no install of Supabase CLI)
In PowerShell, in this `backend` folder:
```powershell
npx supabase@latest login
npx supabase@latest link --project-ref <PROJECT_REF>        # the code in your project URL: https://<PROJECT_REF>.supabase.co
npx supabase@latest secrets set --env-file supabase/.env.secrets
npx supabase@latest functions deploy import-recipe --use-api
npx supabase@latest functions deploy tag-prep-steps --use-api
npx supabase@latest functions deploy weekly-review --use-api
npx supabase@latest functions deploy dish-scout --use-api
```
`--use-api` means Docker is not needed. (The dashboard's in-browser function editor cannot include the shared
`_shared` folder, so use the CLI.) The functions get `SUPABASE_URL`, `SUPABASE_ANON_KEY` and
`SUPABASE_SERVICE_ROLE_KEY` automatically.

Optional logs: Dashboard > Edge Functions > a function > Logs.

## 7. Connect the app
Dashboard > **Project Settings > API**: copy **Project URL** and the **anon public** key.
In the app: **Settings > Cloud sync**, paste both, then sign in with your email + password. Never paste the
`service_role` key into the app.

## What each function takes (POST, `Authorization: Bearer <user JWT>`)
| Function | Body | Returns |
|---|---|---|
| `import-recipe` | `{kind:"url"\|"text"\|"photo", input, photoBase64?}` | `{dish, warnings[]}` |
| `tag-prep-steps` | `{name, ingredients[], steps[], mealType?}` | `{prepTasks[]}` |
| `weekly-review` | the summary object itself (also accepts `{summary:{...}}`) | `{title, body, swaps[{dropDishId,reason}], focus[]}` |
| `dish-scout` | `{count 1-5, traditions?[], avoidIds[], avoidNames?[], pantry[]}` | `{dishes[]}` |

Errors: `{error:{code,message}}` with status 400 (bad input), 401, 402 (cap reached), 403 (not a member),
413, 422, 502 (model error), 500.

## Tests (optional)
With Deno installed: `deno test supabase/functions/_shared/` (JSON-LD extraction, HTML text, cost estimate).

## Web push reminders (self-hosted stack only)
Migration `0005_push.sql`, functions `push-subscribe` and `send-reminders`, secrets `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY`,
`VAPID_SUBJECT`, `CRON_SECRET`, and a 10-minute server cron. The steps are in `selfhost/README.md` ("Web push reminders").
On the hosted Supabase project you would deploy the two functions with the CLI, set the four secrets, and call
`send-reminders` from a scheduler (pg_cron or an external cron) with the `x-cron-secret` header.
