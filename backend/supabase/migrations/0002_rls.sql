-- RLS 0002: members of a household can select/insert/update its rows. No delete policy (soft delete via `deleted`).

create or replace function public.is_member(hid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.household_members m where m.household_id = hid and m.user_id = auth.uid());
$$;
revoke all on function public.is_member(uuid) from public;
grant execute on function public.is_member(uuid) to authenticated;

alter table public.households enable row level security;
alter table public.household_members enable row level security;
create policy households_select on public.households for select to authenticated using (public.is_member(id));
create policy members_select on public.household_members for select to authenticated using (public.is_member(household_id));
-- Members are added by the project owner in the SQL editor (see seed.sql); no client write policies.

alter table public.people enable row level security;
create policy people_select on public.people for select to authenticated using (public.is_member(household_id));
create policy people_insert on public.people for insert to authenticated with check (public.is_member(household_id));
create policy people_update on public.people for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.ingredients enable row level security;
create policy ingredients_select on public.ingredients for select to authenticated using (public.is_member(household_id));
create policy ingredients_insert on public.ingredients for insert to authenticated with check (public.is_member(household_id));
create policy ingredients_update on public.ingredients for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.substitutions enable row level security;
create policy substitutions_select on public.substitutions for select to authenticated using (public.is_member(household_id));
create policy substitutions_insert on public.substitutions for insert to authenticated with check (public.is_member(household_id));
create policy substitutions_update on public.substitutions for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.components enable row level security;
create policy components_select on public.components for select to authenticated using (public.is_member(household_id));
create policy components_insert on public.components for insert to authenticated with check (public.is_member(household_id));
create policy components_update on public.components for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.dishes enable row level security;
create policy dishes_select on public.dishes for select to authenticated using (public.is_member(household_id));
create policy dishes_insert on public.dishes for insert to authenticated with check (public.is_member(household_id));
create policy dishes_update on public.dishes for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.plan_entries enable row level security;
create policy plan_entries_select on public.plan_entries for select to authenticated using (public.is_member(household_id));
create policy plan_entries_insert on public.plan_entries for insert to authenticated with check (public.is_member(household_id));
create policy plan_entries_update on public.plan_entries for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.shopping_items enable row level security;
create policy shopping_items_select on public.shopping_items for select to authenticated using (public.is_member(household_id));
create policy shopping_items_insert on public.shopping_items for insert to authenticated with check (public.is_member(household_id));
create policy shopping_items_update on public.shopping_items for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.pantry_stocks enable row level security;
create policy pantry_stocks_select on public.pantry_stocks for select to authenticated using (public.is_member(household_id));
create policy pantry_stocks_insert on public.pantry_stocks for insert to authenticated with check (public.is_member(household_id));
create policy pantry_stocks_update on public.pantry_stocks for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.freezer_bags enable row level security;
create policy freezer_bags_select on public.freezer_bags for select to authenticated using (public.is_member(household_id));
create policy freezer_bags_insert on public.freezer_bags for insert to authenticated with check (public.is_member(household_id));
create policy freezer_bags_update on public.freezer_bags for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.prep_sessions enable row level security;
create policy prep_sessions_select on public.prep_sessions for select to authenticated using (public.is_member(household_id));
create policy prep_sessions_insert on public.prep_sessions for insert to authenticated with check (public.is_member(household_id));
create policy prep_sessions_update on public.prep_sessions for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.ratings enable row level security;
create policy ratings_select on public.ratings for select to authenticated using (public.is_member(household_id));
create policy ratings_insert on public.ratings for insert to authenticated with check (public.is_member(household_id));
create policy ratings_update on public.ratings for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.weigh_ins enable row level security;
create policy weigh_ins_select on public.weigh_ins for select to authenticated using (public.is_member(household_id));
create policy weigh_ins_insert on public.weigh_ins for insert to authenticated with check (public.is_member(household_id));
create policy weigh_ins_update on public.weigh_ins for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.daily_metrics enable row level security;
create policy daily_metrics_select on public.daily_metrics for select to authenticated using (public.is_member(household_id));
create policy daily_metrics_insert on public.daily_metrics for insert to authenticated with check (public.is_member(household_id));
create policy daily_metrics_update on public.daily_metrics for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.exercises enable row level security;
create policy exercises_select on public.exercises for select to authenticated using (public.is_member(household_id));
create policy exercises_insert on public.exercises for insert to authenticated with check (public.is_member(household_id));
create policy exercises_update on public.exercises for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.programs enable row level security;
create policy programs_select on public.programs for select to authenticated using (public.is_member(household_id));
create policy programs_insert on public.programs for insert to authenticated with check (public.is_member(household_id));
create policy programs_update on public.programs for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.workout_sessions enable row level security;
create policy workout_sessions_select on public.workout_sessions for select to authenticated using (public.is_member(household_id));
create policy workout_sessions_insert on public.workout_sessions for insert to authenticated with check (public.is_member(household_id));
create policy workout_sessions_update on public.workout_sessions for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.workout_sets enable row level security;
create policy workout_sets_select on public.workout_sets for select to authenticated using (public.is_member(household_id));
create policy workout_sets_insert on public.workout_sets for insert to authenticated with check (public.is_member(household_id));
create policy workout_sets_update on public.workout_sets for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.import_jobs enable row level security;
create policy import_jobs_select on public.import_jobs for select to authenticated using (public.is_member(household_id));
create policy import_jobs_insert on public.import_jobs for insert to authenticated with check (public.is_member(household_id));
create policy import_jobs_update on public.import_jobs for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

alter table public.coach_notes enable row level security;
create policy coach_notes_select on public.coach_notes for select to authenticated using (public.is_member(household_id));
create policy coach_notes_insert on public.coach_notes for insert to authenticated with check (public.is_member(household_id));
create policy coach_notes_update on public.coach_notes for update to authenticated using (public.is_member(household_id)) with check (public.is_member(household_id));

-- Realtime (optional): uncomment to let the app listen for changes.
-- alter publication supabase_realtime add table public.people, public.ingredients, public.substitutions, public.components, public.dishes, public.plan_entries, public.shopping_items, public.pantry_stocks, public.freezer_bags, public.prep_sessions, public.ratings, public.weigh_ins, public.daily_metrics, public.exercises, public.programs, public.workout_sessions, public.workout_sets, public.import_jobs, public.coach_notes;
