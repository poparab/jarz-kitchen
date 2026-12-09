-- Jarz Kitchen schema 0001: one table per synced drift table (mirrors lib/core/db/tables.dart).
-- Generated from tables.dart; columns are drift's snake_case names. *_json columns are text holding JSON.

create table public.households (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'Household',
  created_at timestamptz not null default now()
);

create table public.household_members (
  household_id uuid not null references public.households(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  person text not null check (person in ('him','her')),
  primary key (household_id, user_id),
  unique (household_id, person)
);
create index household_members_user_idx on public.household_members (user_id);

create table public.people (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  name text not null,
  height_cm double precision,
  start_kg double precision,
  goal_kg double precision,
  kcal_min integer,
  kcal_max integer,
  protein_min_g integer,
  protein_max_g integer,
  fiber_min_g integer,
  portion_factor double precision not null default 1.0,
  exclusions_json text not null default '[]',
  ttc_safety boolean not null default false
);
create index people_household_updated_idx on public.people (household_id, updated_at);

create table public.ingredients (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  name_en text not null,
  name_ar text,
  category text not null,
  default_shop text not null default 'grocery',
  unit text not null default 'g',
  grams_per_piece double precision,
  kcal100 double precision,
  protein100 double precision,
  carbs100 double precision,
  fat100 double precision,
  fiber100 double precision,
  nutrition_source text,
  role text,
  approved boolean not null default true,
  notes text,
  flags_json text not null default '[]'
);
create index ingredients_household_updated_idx on public.ingredients (household_id, updated_at);

create table public.substitutions (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  from_name text not null,
  to_name text not null,
  note text
);
create index substitutions_household_updated_idx on public.substitutions (household_id, updated_at);

create table public.components (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  name text not null,
  name_ar text,
  role text not null,
  ingredients_json text not null default '[]',
  steps_json text not null default '[]',
  keeps_days integer,
  freezable boolean not null default false,
  heat integer not null default 0,
  notes text
);
create index components_household_updated_idx on public.components (household_id, updated_at);

create table public.dishes (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  name text not null,
  name_ar text,
  meal_type text not null,
  protein_type text,
  tradition text,
  heat integer not null default 1,
  difficulty text not null default 'easy',
  active_min integer,
  total_min integer,
  status text not null default 'active',
  source text not null default 'manual',
  source_url text,
  equipment text,
  summary text,
  components_json text not null default '[]',
  ingredients_json text not null default '[]',
  steps_json text not null default '[]',
  prep_tasks_json text not null default '[]',
  freezer_json text not null default '{}',
  safety_json text not null default '{}',
  split_note text,
  carb_side text,
  kcal_per_portion double precision,
  protein_per_portion double precision,
  carbs_per_portion double precision,
  fiber_per_portion double precision,
  cost_note text,
  photo_url text,
  tags_json text not null default '[]',
  tweak_notes text
);
create index dishes_household_updated_idx on public.dishes (household_id, updated_at);

create table public.plan_entries (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  day timestamptz not null,
  slot text not null,
  dish_id text,
  free_text text,
  carb_day boolean not null default false,
  status text not null default 'planned',
  note text
);
create index plan_entries_household_updated_idx on public.plan_entries (household_id, updated_at);

create table public.shopping_items (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  week_start timestamptz not null,
  ingredient_id text,
  name text not null,
  qty double precision,
  unit text,
  shop text not null,
  checked boolean not null default false,
  manual boolean not null default false,
  price_egp double precision,
  note text
);
create index shopping_items_household_updated_idx on public.shopping_items (household_id, updated_at);

create table public.pantry_stocks (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  ingredient_id text,
  name text not null,
  location text not null,
  qty double precision,
  unit text,
  use_by timestamptz
);
create index pantry_stocks_household_updated_idx on public.pantry_stocks (household_id, updated_at);

create table public.freezer_bags (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  dish_id text,
  label text not null,
  protein text,
  treatment text,
  split text,
  cook_day timestamptz,
  packed_on timestamptz not null,
  use_by timestamptz,
  location text not null default 'freezer',
  status text not null default 'frozen',
  at_thaw text,
  emergency_buffer boolean not null default false
);
create index freezer_bags_household_updated_idx on public.freezer_bags (household_id, updated_at);

create table public.prep_sessions (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  day timestamptz not null,
  kind text not null,
  timeline_json text not null default '[]',
  done_json text not null default '{}',
  start_at timestamptz
);
create index prep_sessions_household_updated_idx on public.prep_sessions (household_id, updated_at);

create table public.ratings (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  dish_id text not null,
  person text not null,
  day timestamptz not null,
  verdict text not null,
  stars integer,
  note text
);
create index ratings_household_updated_idx on public.ratings (household_id, updated_at);

create table public.weigh_ins (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  person text not null,
  day timestamptz not null,
  kg double precision not null,
  waist_cm double precision,
  source text not null default 'manual'
);
create index weigh_ins_household_updated_idx on public.weigh_ins (household_id, updated_at);

create table public.daily_metrics (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  person text not null,
  day timestamptz not null,
  steps integer,
  sleep_hours double precision,
  systolic integer,
  diastolic integer,
  fasting_glucose double precision,
  water_l double precision,
  source text not null default 'manual'
);
create index daily_metrics_household_updated_idx on public.daily_metrics (household_id, updated_at);

create table public.exercises (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  name text not null,
  name_ar text,
  muscle text not null,
  equipment_json text not null default '[]',
  home_ok boolean not null default true,
  gym_ok boolean not null default true,
  low_impact boolean not null default true,
  measure text not null default 'reps',
  cues text,
  regressions_json text not null default '[]',
  progressions_json text not null default '[]',
  image_url text
);
create index exercises_household_updated_idx on public.exercises (household_id, updated_at);

create table public.programs (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  name text not null,
  mode text not null,
  person text not null default 'him',
  description text,
  days_json text not null default '[]',
  active boolean not null default false
);
create index programs_household_updated_idx on public.programs (household_id, updated_at);

create table public.workout_sessions (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  person text not null,
  started_at timestamptz not null,
  ended_at timestamptz,
  mode text not null,
  program_id text,
  day_index integer,
  rpe integer,
  note text
);
create index workout_sessions_household_updated_idx on public.workout_sessions (household_id, updated_at);

create table public.workout_sets (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  session_id text not null,
  exercise_id text not null,
  set_index integer not null,
  reps integer,
  weight_kg double precision,
  rir integer,
  seconds integer,
  meters double precision,
  completed boolean not null default true
);
create index workout_sets_household_updated_idx on public.workout_sets (household_id, updated_at);

create table public.import_jobs (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  kind text not null,
  input text not null,
  status text not null default 'queued',
  result_json text,
  error text
);
create index import_jobs_household_updated_idx on public.import_jobs (household_id, updated_at);

create table public.coach_notes (
  id text primary key,
  household_id uuid not null references public.households(id) on delete cascade,
  updated_at timestamptz not null default now(),
  deleted boolean not null default false,
  week_start timestamptz not null,
  kind text not null,
  title text not null,
  body text not null,
  payload_json text,
  accepted boolean not null default false
);
create index coach_notes_household_updated_idx on public.coach_notes (household_id, updated_at);
