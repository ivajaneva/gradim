-- Who reads which rows (#19).
-- Tasks and contractors are checked by project and company, not by exact rows,
-- so the checks do not depend on the seed data (#20). The same goes for defects.
-- Photos are checked on the test's own three photos only, because e...33 is
-- linked to two projects and the joins would hide the second one.
-- Seed: company 1..01; director 2..01, engineer1 2..02 (Liman 4 = 4..01),
-- engineer2 2..03 (Zlatibor = 4..02). Fixtures below are rolled back.
begin;
create extension if not exists pgtap with schema extensions;
select plan(64);

-- ---------------------------------------------------------------------------
-- Fixtures
-- ---------------------------------------------------------------------------
-- Another company with its own director, project, phase, task and contractor.
-- Its director is also listed as a member of Liman 4, which must grant nothing.
insert into public.company (id, name) values
  ('f0000000-0000-0000-0000-000000000001', 'Other company');
insert into auth.users (id, email) values
  ('f0000000-0000-0000-0000-000000000002', 'other-director@gradim.test'),
  ('f0000000-0000-0000-0000-000000000003', 'no-profile@gradim.test');
insert into public.profile (id, company_id, full_name, role) values
  ('f0000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-000000000001',
   'Other director', 'director');
insert into public.project (id, company_id, name, type) values
  ('f0000000-0000-0000-0000-000000000004', 'f0000000-0000-0000-0000-000000000001',
   'Other project', 'house');
-- The other project gets its default phases from the trigger (#10).
insert into public.project_member (project_id, profile_id) values
  ('40000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-000000000002');
insert into public.contractor (company_id, name) values
  ('f0000000-0000-0000-0000-000000000001', 'Other contractor');

-- Tasks: Liman 4 whole building, Zlatibor one apartment, other company.
insert into public.task (id, project_phase_id, scope, activity)
select 'e0000000-0000-0000-0000-000000000001', id, 'building', 'Tiling'
from public.project_phase
where project_id = '40000000-0000-0000-0000-000000000001'
  and phase_id = '30000000-0000-0000-0000-000000000014';
insert into public.task (id, project_phase_id, scope, activity)
select 'e0000000-0000-0000-0000-000000000002', id, 'apartments', 'Tiling'
from public.project_phase
where project_id = '40000000-0000-0000-0000-000000000002'
  and phase_id = '30000000-0000-0000-0000-000000000014';
insert into public.task (id, project_phase_id, scope, activity)
select 'e0000000-0000-0000-0000-000000000003', id, 'building', 'Site survey'
from public.project_phase
where project_id = 'f0000000-0000-0000-0000-000000000004'
  and phase_id = '30000000-0000-0000-0000-000000000001';
insert into public.task_apartment (task_id, apartment_id)
select 'e0000000-0000-0000-0000-000000000002', id
from public.apartment
where floor_id = '50000000-0000-0000-0000-000000000020';

insert into public.defect (id, task_id, code) values
  ('e0000000-0000-0000-0000-000000000011', 'e0000000-0000-0000-0000-000000000001', 'TEST-1'),
  ('e0000000-0000-0000-0000-000000000012', 'e0000000-0000-0000-0000-000000000002', 'TEST-2'),
  ('e0000000-0000-0000-0000-000000000013', 'e0000000-0000-0000-0000-000000000003', 'TEST-3');
insert into public.defect_event (defect_id, new_status) values
  ('e0000000-0000-0000-0000-000000000011', 'open'),
  ('e0000000-0000-0000-0000-000000000012', 'open'),
  ('e0000000-0000-0000-0000-000000000013', 'open');

-- Photos: Liman 4 task, Zlatibor defect, and one linked to both projects.
insert into public.photo (id, task_id, defect_id, storage_path) values
  ('e0000000-0000-0000-0000-000000000031', 'e0000000-0000-0000-0000-000000000001', null,
   '40000000-0000-0000-0000-000000000001/tasks/e0000000-0000-0000-0000-000000000031.jpg'),
  ('e0000000-0000-0000-0000-000000000032', null, 'e0000000-0000-0000-0000-000000000012',
   '40000000-0000-0000-0000-000000000002/defects/e0000000-0000-0000-0000-000000000032.jpg'),
  ('e0000000-0000-0000-0000-000000000033', 'e0000000-0000-0000-0000-000000000001',
   'e0000000-0000-0000-0000-000000000012',
   '40000000-0000-0000-0000-000000000001/tasks/e0000000-0000-0000-0000-000000000033.jpg');

-- Calendar and material on Liman 4: no access for anyone yet.
insert into public.appointment (project_id, type, starts_at) values
  ('40000000-0000-0000-0000-000000000001', 'arrival', now());
insert into public.material (id, project_id, name, unit) values
  ('e0000000-0000-0000-0000-000000000041', '40000000-0000-0000-0000-000000000001',
   'Tile adhesive', 'bag');
insert into public.material_movement (material_id, type, quantity) values
  ('e0000000-0000-0000-0000-000000000041', 'order', 10);
insert into public.material_request (material_id, project_id, quantity) values
  ('e0000000-0000-0000-0000-000000000041', '40000000-0000-0000-0000-000000000001', 5);

-- ---------------------------------------------------------------------------
-- Director: every project of the company, nothing of the other company
-- ---------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select is(array(select id from public.project order by 1),
  '{40000000-0000-0000-0000-000000000001,40000000-0000-0000-0000-000000000002}'::uuid[],
  'director: project');
select is(array(select distinct project_id from public.project_member order by 1),
  '{40000000-0000-0000-0000-000000000001,40000000-0000-0000-0000-000000000002}'::uuid[],
  'director: project_member');
select is(array(select distinct project_id from public.project_phase order by 1),
  '{40000000-0000-0000-0000-000000000001,40000000-0000-0000-0000-000000000002}'::uuid[],
  'director: project_phase');
select is(array(select distinct project_id from public.floor order by 1),
  '{40000000-0000-0000-0000-000000000001,40000000-0000-0000-0000-000000000002}'::uuid[],
  'director: floor');
select is((select count(*) from public.apartment), 26::bigint, 'director: apartment');
select is(array(select distinct pp.project_id from public.task as t
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000001,40000000-0000-0000-0000-000000000002}'::uuid[],
  'director: task');
select is(array(select distinct pp.project_id from public.task_apartment as ta
        join public.task as t on t.id = ta.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000001,40000000-0000-0000-0000-000000000002}'::uuid[],
  'director: task_apartment');
select is(array(select distinct pp.project_id from public.defect as d
        join public.task as t on t.id = d.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000001,40000000-0000-0000-0000-000000000002}'::uuid[],
  'director: defect');
select is(array(select distinct pp.project_id from public.defect_event as de
        join public.defect as d on d.id = de.defect_id
        join public.task as t on t.id = d.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000001,40000000-0000-0000-0000-000000000002}'::uuid[],
  'director: defect_event');
select is(array(select id from public.photo where id::text like 'e0000000-%' order by 1),
  '{e0000000-0000-0000-0000-000000000031,e0000000-0000-0000-0000-000000000032,e0000000-0000-0000-0000-000000000033}'::uuid[],
  'director: photo');
select is(array(select id from public.company order by 1),
  '{10000000-0000-0000-0000-000000000001}'::uuid[], 'director: company');
select is((select count(*) from public.profile), 3::bigint, 'director: profile');
select is(array(select distinct company_id from public.contractor order by 1), '{10000000-0000-0000-0000-000000000001}'::uuid[], 'director: contractor');
select is((select count(*) from public.phase), 22::bigint, 'director: default phases');
select is((select count(*) from public.room_type), 14::bigint, 'director: room types');
select is((select count(*) from public.appointment), 0::bigint, 'director: no appointment');
select is((select count(*) from public.material), 0::bigint, 'director: no material');
select is((select count(*) from public.material_movement), 0::bigint,
  'director: no material_movement');
select is((select count(*) from public.material_request), 0::bigint,
  'director: no material_request');

-- ---------------------------------------------------------------------------
-- Engineer 1: only Liman 4
-- ---------------------------------------------------------------------------
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000002", "role": "authenticated"}';

select is(array(select id from public.project order by 1),
  '{40000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: project');
select is(array(select distinct project_id from public.project_member order by 1),
  '{40000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: project_member');
select is(array(select distinct project_id from public.project_phase order by 1),
  '{40000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: project_phase');
select is(array(select distinct project_id from public.floor order by 1),
  '{40000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: floor');
select is((select count(*) from public.apartment), 24::bigint, 'engineer1: apartment');
select is(array(select distinct pp.project_id from public.task as t
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: task');
select is(array(select distinct pp.project_id from public.task_apartment as ta
        join public.task as t on t.id = ta.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: task_apartment');
select is(array(select distinct pp.project_id from public.defect as d
        join public.task as t on t.id = d.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: defect');
select is(array(select distinct pp.project_id from public.defect_event as de
        join public.defect as d on d.id = de.defect_id
        join public.task as t on t.id = d.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: defect_event');
select is(array(select id from public.photo where id::text like 'e0000000-%' order by 1),
  '{e0000000-0000-0000-0000-000000000031}'::uuid[],
  'engineer1: photo (not the one linked to a Zlatibor defect)');
select is(array(select id from public.company order by 1),
  '{10000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: company');
select is((select count(*) from public.profile), 3::bigint, 'engineer1: profile');
select is(array(select distinct company_id from public.contractor order by 1), '{10000000-0000-0000-0000-000000000001}'::uuid[], 'engineer1: contractor');
select is((select count(*) from public.phase), 22::bigint, 'engineer1: default phases');
select is((select count(*) from public.room_type), 14::bigint, 'engineer1: room types');

-- ---------------------------------------------------------------------------
-- Engineer 2: only Zlatibor
-- ---------------------------------------------------------------------------
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000003", "role": "authenticated"}';

select is(array(select id from public.project order by 1),
  '{40000000-0000-0000-0000-000000000002}'::uuid[], 'engineer2: project');
select is(array(select distinct project_id from public.project_member order by 1),
  '{40000000-0000-0000-0000-000000000002}'::uuid[], 'engineer2: project_member');
select is(array(select distinct project_id from public.project_phase order by 1),
  '{40000000-0000-0000-0000-000000000002}'::uuid[], 'engineer2: project_phase');
select is(array(select distinct project_id from public.floor order by 1),
  '{40000000-0000-0000-0000-000000000002}'::uuid[], 'engineer2: floor');
select is((select count(*) from public.apartment), 2::bigint, 'engineer2: apartment');
select is(array(select distinct pp.project_id from public.task as t
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000002}'::uuid[], 'engineer2: task');
select is(array(select distinct pp.project_id from public.task_apartment as ta
        join public.task as t on t.id = ta.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000002}'::uuid[], 'engineer2: task_apartment');
select is(array(select distinct pp.project_id from public.defect as d
        join public.task as t on t.id = d.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000002}'::uuid[], 'engineer2: defect');
select is(array(select distinct pp.project_id from public.defect_event as de
        join public.defect as d on d.id = de.defect_id
        join public.task as t on t.id = d.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{40000000-0000-0000-0000-000000000002}'::uuid[], 'engineer2: defect_event');
select is(array(select id from public.photo where id::text like 'e0000000-%' order by 1),
  '{e0000000-0000-0000-0000-000000000032}'::uuid[],
  'engineer2: photo (not the one linked to a Liman 4 task)');
select is(array(select id from public.company order by 1),
  '{10000000-0000-0000-0000-000000000001}'::uuid[], 'engineer2: company');
select is((select count(*) from public.profile), 3::bigint, 'engineer2: profile');
select is(array(select distinct company_id from public.contractor order by 1), '{10000000-0000-0000-0000-000000000001}'::uuid[], 'engineer2: contractor');
select is((select count(*) from public.phase), 22::bigint, 'engineer2: default phases');
select is((select count(*) from public.room_type), 14::bigint, 'engineer2: room types');

-- ---------------------------------------------------------------------------
-- Director of another company: only their own data
-- ---------------------------------------------------------------------------
set local request.jwt.claims = '{"sub": "f0000000-0000-0000-0000-000000000002", "role": "authenticated"}';

select is(array(select id from public.project order by 1),
  '{f0000000-0000-0000-0000-000000000004}'::uuid[], 'other director: own project only');
select is((select count(*) from public.project_member), 0::bigint,
  'other director: not even their own membership in Liman 4');
select is(array(select distinct pp.project_id from public.task as t
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{f0000000-0000-0000-0000-000000000004}'::uuid[], 'other director: task');
select is(array(select distinct pp.project_id from public.defect as d
        join public.task as t on t.id = d.task_id
        join public.project_phase as pp on pp.id = t.project_phase_id order by 1),
  '{f0000000-0000-0000-0000-000000000004}'::uuid[], 'other director: defect');
select is(array(select id from public.company order by 1),
  '{f0000000-0000-0000-0000-000000000001}'::uuid[], 'other director: company');
select is((select count(*) from public.profile), 1::bigint, 'other director: profile');
select is(array(select distinct company_id from public.contractor order by 1), '{f0000000-0000-0000-0000-000000000001}'::uuid[], 'other director: contractor');

-- ---------------------------------------------------------------------------
-- Account without a profile: nothing of any company
-- ---------------------------------------------------------------------------
set local request.jwt.claims = '{"sub": "f0000000-0000-0000-0000-000000000003", "role": "authenticated"}';

select is((select count(*) from public.project), 0::bigint, 'no profile: project');
select is((select count(*) from public.company), 0::bigint, 'no profile: company');
select is((select count(*) from public.profile), 0::bigint, 'no profile: profile');
select is((select count(*) from public.contractor), 0::bigint, 'no profile: contractor');
select is((select count(*) from public.task), 0::bigint, 'no profile: task');

-- ---------------------------------------------------------------------------
-- Not signed in: no grants on project data, reference data stays readable
-- ---------------------------------------------------------------------------
reset role;
set local role anon;
set local request.jwt.claims = '{"role": "anon"}';

select throws_ok('select * from public.project', '42501', null, 'anon: project');
select throws_ok('select * from public.contractor', '42501', null, 'anon: contractor');
select is((select count(*) from public.room_type), 14::bigint, 'anon: room types');

reset role;
select * from finish();
rollback;
