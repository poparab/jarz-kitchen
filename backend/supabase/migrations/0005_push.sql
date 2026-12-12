-- 0005: web push reminders (Reem on iPhone Safari / Home Screen app, and anyone else who opts in).
-- Idempotent: safe to run more than once. Used by the push-subscribe and send-reminders edge functions.

create table if not exists public.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  person text not null check (person in ('him','her')),
  endpoint text not null unique,
  p256dh text not null,
  auth text not null,
  kinds text[] not null default '{}',   -- dinner_setout | thaw | breakfast | prep_start | plan_week
  lang text not null default 'en' check (lang in ('en','ar')),
  created_at timestamptz not null default now(),
  last_ok_at timestamptz,
  failures integer not null default 0
);
create index if not exists push_subscriptions_household_idx on public.push_subscriptions (household_id);
create index if not exists push_subscriptions_user_idx on public.push_subscriptions (user_id);

-- One row per reminder already sent, so a cron tick never sends twice. Written by the service role only.
create table if not exists public.push_sent (
  household_id uuid not null references public.households(id) on delete cascade,
  kind text not null,
  ref text not null,           -- the date (or session id + start) the reminder was about
  person text not null check (person in ('him','her')),
  sent_at timestamptz not null default now(),
  unique (household_id, kind, ref, person)
);

alter table public.push_subscriptions enable row level security;
drop policy if exists push_subscriptions_select on public.push_subscriptions;
create policy push_subscriptions_select on public.push_subscriptions for select to authenticated
  using (user_id = auth.uid() and public.is_member(household_id));
drop policy if exists push_subscriptions_insert on public.push_subscriptions;
create policy push_subscriptions_insert on public.push_subscriptions for insert to authenticated
  with check (user_id = auth.uid() and public.is_member(household_id));
drop policy if exists push_subscriptions_update on public.push_subscriptions;
create policy push_subscriptions_update on public.push_subscriptions for update to authenticated
  using (user_id = auth.uid() and public.is_member(household_id))
  with check (user_id = auth.uid() and public.is_member(household_id));
drop policy if exists push_subscriptions_delete on public.push_subscriptions;
create policy push_subscriptions_delete on public.push_subscriptions for delete to authenticated
  using (user_id = auth.uid() and public.is_member(household_id));

alter table public.push_sent enable row level security;   -- no policies: service role only

grant select, insert, update, delete on public.push_subscriptions to authenticated;
grant all on public.push_subscriptions, public.push_sent to service_role;
