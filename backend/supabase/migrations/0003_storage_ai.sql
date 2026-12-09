-- 0003: private photo bucket + AI usage / spend cap tables.

-- Storage: bucket `photos` (private). Object path convention: <household_id>/<anything>.
-- Members can read/write only objects whose first folder is their household id.
insert into storage.buckets (id, name, public)
values ('photos', 'photos', false)
on conflict (id) do nothing;

create policy photos_select on storage.objects for select to authenticated
  using (bucket_id = 'photos' and public.is_member(((storage.foldername(name))[1])::uuid));
create policy photos_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and public.is_member(((storage.foldername(name))[1])::uuid));
create policy photos_update on storage.objects for update to authenticated
  using (bucket_id = 'photos' and public.is_member(((storage.foldername(name))[1])::uuid))
  with check (bucket_id = 'photos' and public.is_member(((storage.foldername(name))[1])::uuid));
-- No delete policy (keep photos; remove in the dashboard if ever needed).

-- AI usage log. Written ONLY by Edge Functions with the service role (no insert policy for clients).
create table public.ai_usage (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  month text not null,                 -- 'YYYY-MM' (UTC)
  function text not null,              -- import-recipe | tag-prep-steps | weekly-review | dish-scout
  input_tokens integer not null default 0,
  output_tokens integer not null default 0,
  usd numeric not null default 0,
  created_at timestamptz not null default now()
);
create index ai_usage_household_month_idx on public.ai_usage (household_id, month);

create table public.ai_settings (
  household_id uuid primary key references public.households(id) on delete cascade,
  monthly_cap_usd numeric not null default 10
);

alter table public.ai_usage enable row level security;
alter table public.ai_settings enable row level security;
create policy ai_usage_select on public.ai_usage for select to authenticated using (public.is_member(household_id));
create policy ai_settings_select on public.ai_settings for select to authenticated using (public.is_member(household_id));
-- Change the cap in the dashboard (Table editor > ai_settings) or the SQL editor.
