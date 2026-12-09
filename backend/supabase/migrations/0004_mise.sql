-- 0004: weekly mise en place (mirrors drift schema v2, see app/CONTRACT_mise.md).
-- Idempotent: safe to run more than once.

-- Components: shelf life in the freezer, yield, finish-at-service lines, prep timing.
alter table public.components add column if not exists freezer_days integer;
alter table public.components add column if not exists yield_qty double precision;
alter table public.components add column if not exists yield_unit text;
alter table public.components add column if not exists finish_json text not null default '[]';
alter table public.components add column if not exists prep_json text not null default '{}';

-- Dishes: the service card (pull / fire / finish).
alter table public.dishes add column if not exists service_json text not null default '{}';

-- Stock of prepped components.
create table if not exists public.prep_batches (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  component_id text not null,
  name text not null,
  made_on timestamptz not null,
  use_by timestamptz not null,
  qty double precision not null,
  qty_left double precision not null,
  unit text not null default 'g',
  location text not null default 'fridge',
  session_id text,
  status text not null default 'active'
);
create index if not exists prep_batches_household_updated_idx on public.prep_batches (household_id, updated_at);

alter table public.prep_batches enable row level security;

drop policy if exists prep_batches_select on public.prep_batches;
create policy prep_batches_select on public.prep_batches for select to authenticated using (public.is_member(household_id));
drop policy if exists prep_batches_insert on public.prep_batches;
create policy prep_batches_insert on public.prep_batches for insert to authenticated with check (public.is_member(household_id));
drop policy if exists prep_batches_update on public.prep_batches;
create policy prep_batches_update on public.prep_batches for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

grant select, insert, update on public.prep_batches to authenticated;
