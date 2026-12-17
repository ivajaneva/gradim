-- The project_summary view: counters and access (#9).
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

-- Own test data (rolled back). Only the company and the users come from the seed:
-- director 2..01, engineer 2..02.
insert into public.project (id, company_id, name, type) values
  ('f9000000-0000-0000-0000-00000000000a', '10000000-0000-0000-0000-000000000001', 'Project A', 'house'),
  ('f9000000-0000-0000-0000-00000000000b', '10000000-0000-0000-0000-000000000001', 'Empty project B', 'house');
insert into public.project_member (project_id, profile_id) values
  ('f9000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-000000000001'),
  ('f9000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-000000000002');

insert into public.floor (id, project_id, label, sort_order) values
  ('f9000000-0000-0000-0000-0000000000f1', 'f9000000-0000-0000-0000-00000000000a', 'Ground floor', 0),
  ('f9000000-0000-0000-0000-0000000000f2', 'f9000000-0000-0000-0000-00000000000a', '1st floor', 1);
insert into public.apartment (floor_id, label) values
  ('f9000000-0000-0000-0000-0000000000f1', '1'),
  ('f9000000-0000-0000-0000-0000000000f2', '2'),
  ('f9000000-0000-0000-0000-0000000000f2', '3');

-- A new project gets the default phases automatically. Switch Painting off.
update public.project_phase set is_active = false
where project_id = 'f9000000-0000-0000-0000-00000000000a'
  and phase_id = '30000000-0000-0000-0000-000000000013';

-- Four tasks in Tiling (active) and one late task in Painting (switched off).
insert into public.task (project_phase_id, scope, activity, status, due_date)
select pp.id, 'building', t.activity, t.status, current_date + t.days
from (values
  ('30000000-0000-0000-0000-000000000014'::uuid, 'Done late', 'completed', -5),
  ('30000000-0000-0000-0000-000000000014', 'Running late', 'in_progress', -3),
  ('30000000-0000-0000-0000-000000000014', 'Due today', 'in_progress', 0),
  ('30000000-0000-0000-0000-000000000014', 'Not started late', 'not_started', -1),
  ('30000000-0000-0000-0000-000000000013', 'Switched off', 'not_started', -10)
) as t(phase_id, activity, status, days)
join public.project_phase pp on pp.phase_id = t.phase_id
  and pp.project_id = 'f9000000-0000-0000-0000-00000000000a';

select results_eq(
  $$select total_tasks, completed_tasks, in_progress_tasks, not_started_tasks
    from public.project_summary where project_id = 'f9000000-0000-0000-0000-00000000000a'$$,
  $$values (4::bigint, 1::bigint, 2::bigint, 1::bigint)$$,
  'task counts, without the switched off phase');
select is((select overdue_tasks from public.project_summary
           where project_id = 'f9000000-0000-0000-0000-00000000000a'), 2::bigint,
  'completed tasks and tasks due today are not late');
select is((select days_late from public.project_summary
           where project_id = 'f9000000-0000-0000-0000-00000000000a'), 3,
  'days late of the oldest late task');
select is((select engineer_count from public.project_summary
           where project_id = 'f9000000-0000-0000-0000-00000000000a'), 1::bigint,
  'the director is not counted as an engineer');
select is((select phases_in_progress from public.project_summary
           where project_id = 'f9000000-0000-0000-0000-00000000000a'), array['Tiling'],
  'a phase with two running tasks is listed once');
select results_eq(
  $$select floor_count, apartment_count from public.project_summary
    where project_id = 'f9000000-0000-0000-0000-00000000000a'$$,
  $$values (2::bigint, 3::bigint)$$,
  'floors and apartments');
select results_eq(
  $$select total_tasks, completed_tasks, in_progress_tasks, not_started_tasks,
      overdue_tasks, days_late, engineer_count, phases_in_progress,
      floor_count, apartment_count
    from public.project_summary where project_id = 'f9000000-0000-0000-0000-00000000000b'$$,
  $$values (0::bigint, 0::bigint, 0::bigint, 0::bigint, 0::bigint, 0, 0::bigint,
      '{}'::text[], 0::bigint, 0::bigint)$$,
  'an empty project is shown with zeros');

set local role authenticated;

set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is(
  array(select name from public.project_summary
        where project_id::text like 'f9000000-%' order by name),
  array['Project A'],
  'engineer: only the own project');

set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is(
  array(select name from public.project_summary
        where project_id::text like 'f9000000-%' order by name),
  array['Empty project B', 'Project A'],
  'director: all projects of the company');

set local role anon;
select throws_ok('select * from public.project_summary', '42501', null,
  'not signed in: no access');

reset role;
select * from finish();
rollback;
