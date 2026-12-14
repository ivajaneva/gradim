-- Helper functions behind the access rules (#19).
-- Seed users: director 2..01, engineer1 2..02 (Liman 4), engineer2 2..03 (Zlatibor).
begin;
create extension if not exists pgtap with schema extensions;
select plan(19);

-- Fixtures (rolled back): a second company with a director who is also listed
-- as a member of Liman 4, and an account without a profile.
insert into public.company (id, name) values
  ('f0000000-0000-0000-0000-000000000001', 'Other company');
insert into auth.users (id, email) values
  ('f0000000-0000-0000-0000-000000000002', 'other-director@gradim.test'),
  ('f0000000-0000-0000-0000-000000000003', 'no-profile@gradim.test');
insert into public.profile (id, company_id, full_name, role) values
  ('f0000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-000000000001',
   'Other director', 'director');
insert into public.project_member (project_id, profile_id) values
  ('40000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-000000000002');

select ok(
  not has_function_privilege('anon', 'private.can_access_project(uuid)', 'execute'),
  'anon cannot execute can_access_project'
);
select ok(
  has_function_privilege('authenticated', 'private.can_access_project(uuid)', 'execute'),
  'authenticated can execute can_access_project'
);

-- Director
set local role authenticated;
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is(private.current_company_id(), '10000000-0000-0000-0000-000000000001'::uuid,
  'director: company');
select ok(private.is_director(), 'director: is_director');
select ok(private.can_access_project('40000000-0000-0000-0000-000000000001'),
  'director: Liman 4');
select ok(private.can_access_project('40000000-0000-0000-0000-000000000002'),
  'director: Zlatibor');
select ok(not private.can_access_project('00000000-0000-0000-0000-000000000000'),
  'director: project that does not exist');

-- Engineer 1
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is(private.current_company_id(), '10000000-0000-0000-0000-000000000001'::uuid,
  'engineer1: company');
select ok(not private.is_director(), 'engineer1: not a director');
select ok(private.can_access_project('40000000-0000-0000-0000-000000000001'),
  'engineer1: Liman 4 (member)');
select ok(not private.can_access_project('40000000-0000-0000-0000-000000000002'),
  'engineer1: not Zlatibor');

-- Engineer 2
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select ok(not private.can_access_project('40000000-0000-0000-0000-000000000001'),
  'engineer2: not Liman 4');
select ok(private.can_access_project('40000000-0000-0000-0000-000000000002'),
  'engineer2: Zlatibor (member)');

-- Director of another company, listed as a member of Liman 4
set local request.jwt.claims = '{"sub": "f0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is(private.current_company_id(), 'f0000000-0000-0000-0000-000000000001'::uuid,
  'other director: own company');
select ok(not private.can_access_project('40000000-0000-0000-0000-000000000001'),
  'other director: membership in another company''s project grants nothing');

-- Account without a profile
set local request.jwt.claims = '{"sub": "f0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is(private.current_company_id(), null::uuid, 'no profile: no company');
select ok(not private.is_director(), 'no profile: not a director');
select ok(not private.can_access_project('40000000-0000-0000-0000-000000000001'),
  'no profile: no project');

-- No user at all
set local request.jwt.claims = '{}';
select ok(not private.can_access_project('40000000-0000-0000-0000-000000000001'),
  'no user: no project');

reset role;
select * from finish();
rollback;
