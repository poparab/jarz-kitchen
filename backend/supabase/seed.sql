-- Run ONCE in the SQL editor after the three migrations. Creates the household and its AI cap.
with h as (
  insert into public.households (name) values ('Jarz household') returning id
)
insert into public.ai_settings (household_id, monthly_cap_usd)
select id, 10 from h;

-- Show the household id (you need it in the next step):
select id, name from public.households;

-- ---------------------------------------------------------------------------
-- AFTER both people have signed up (Authentication > Users > Add user, or via the app),
-- add them as members. Replace the three placeholders with the real values:
--   <HOUSEHOLD_ID>  the id printed above
--   <HIS_USER_UUID> / <HER_USER_UUID>  the "User UID" column in Authentication > Users
--
-- insert into public.household_members (household_id, user_id, person) values
--   ('<HOUSEHOLD_ID>', '<HIS_USER_UUID>', 'him'),
--   ('<HOUSEHOLD_ID>', '<HER_USER_UUID>', 'her');
--
-- Or by email (no need to copy the UUIDs):
--
-- insert into public.household_members (household_id, user_id, person)
-- select '<HOUSEHOLD_ID>', id, 'him' from auth.users where email = 'his@email.example';
-- insert into public.household_members (household_id, user_id, person)
-- select '<HOUSEHOLD_ID>', id, 'her' from auth.users where email = 'her@email.example';
-- ---------------------------------------------------------------------------
