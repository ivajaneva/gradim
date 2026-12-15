-- What the app reads right after sign-in (#6): the user's own profile
-- (name, role, company). An account without a profile reads nothing.
-- Seed: company 1..01; director 2..01, engineer1 2..02, engineer2 2..03.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

-- Fixtures (rolled back): a second company with a director, and an account
-- without a profile (for example a self-registered one).
insert into public.company (id, name) values
  ('f0000000-0000-0000-0000-000000000001', 'Other company');
insert into auth.users (id, email) values
  ('f0000000-0000-0000-0000-000000000002', 'other-director@gradim.test'),
  ('f0000000-0000-0000-0000-000000000003', 'no-profile@gradim.test');
insert into public.profile (id, company_id, full_name, role) values
  ('f0000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-000000000001',
   'Other director', 'director');

-- The query the app runs (AuthRepository.currentProfile).
create function pg_temp.own_profile()
returns table (full_name text, role text, company_id uuid)
language sql
as $$
  select full_name, role, company_id
  from public.profile
  where id = (select auth.uid());
$$;

set local role authenticated;

-- Director
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq(
  'select * from pg_temp.own_profile()',
  $$values ('Marko Jović', 'director', '10000000-0000-0000-0000-000000000001'::uuid)$$,
  'director: reads own name, role and company');
select is((select count(*) from public.profile), 3::bigint,
  'director: reads the profiles of the own company');
select is((select count(*) from public.profile
           where id = 'f0000000-0000-0000-0000-000000000002'), 0::bigint,
  'director: does not read a profile of another company');

-- Engineer 1
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select results_eq(
  'select * from pg_temp.own_profile()',
  $$values ('Ana Stanković', 'engineer', '10000000-0000-0000-0000-000000000001'::uuid)$$,
  'engineer1: reads own name, role and company');
select is((select count(*) from public.profile), 3::bigint,
  'engineer1: reads the profiles of the own company');
select is((select count(*) from public.profile
           where id = 'f0000000-0000-0000-0000-000000000002'), 0::bigint,
  'engineer1: does not read a profile of another company');

-- Engineer 2
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select results_eq(
  'select * from pg_temp.own_profile()',
  $$values ('Nikola Perić', 'engineer', '10000000-0000-0000-0000-000000000001'::uuid)$$,
  'engineer2: reads own name, role and company');

-- Director of another company
set local request.jwt.claims = '{"sub": "f0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.profile), 1::bigint,
  'other director: reads only the own profile');
select is((select count(*) from public.profile
           where company_id = '10000000-0000-0000-0000-000000000001'), 0::bigint,
  'other director: does not read profiles of Aleks Stanovi');

-- Account without a profile: no role, no company, no data
set local request.jwt.claims = '{"sub": "f0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is_empty('select * from pg_temp.own_profile()',
  'no profile: the app finds no own profile');
select is((select count(*) from public.profile), 0::bigint, 'no profile: no profiles');
select is((select count(*) from public.project), 0::bigint, 'no profile: no projects');
select is((select count(*) from public.contractor), 0::bigint, 'no profile: no contractors');

-- Not signed in
reset role;
set local role anon;
set local request.jwt.claims = '{"role": "anon"}';
select throws_ok('select * from public.profile', '42501', null, 'anon: cannot read profiles');

reset role;
select * from finish();
rollback;
