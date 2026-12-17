-- The open_defects column of project_summary (#21).
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);

-- Own test data (rolled back). Only the company and the users come from the seed:
-- director 2..01, engineer 2..02.
insert into public.project (id, company_id, name, type) values
  ('f9100000-0000-0000-0000-00000000000a', '10000000-0000-0000-0000-000000000001', 'Project A', 'house'),
  ('f9100000-0000-0000-0000-00000000000b', '10000000-0000-0000-0000-000000000001', 'Project B', 'house'),
  ('f9100000-0000-0000-0000-00000000000c', '10000000-0000-0000-0000-000000000001', 'Project C without tasks', 'house');
insert into public.project_member (project_id, profile_id) values
  ('f9100000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-000000000001'),
  ('f9100000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-000000000002'),
  ('f9100000-0000-0000-0000-00000000000b', '20000000-0000-0000-0000-000000000001');

-- One task in Tiling in project A and one in project B.
insert into public.task (id, project_phase_id, scope, activity, status)
select t.id, pp.id, 'building', 'Tiling', 'in_progress'
from (values
  ('f9100000-0000-0000-0000-0000000000a1'::uuid, 'f9100000-0000-0000-0000-00000000000a'::uuid),
  ('f9100000-0000-0000-0000-0000000000b1', 'f9100000-0000-0000-0000-00000000000b')
) as t(id, project_id)
join public.project_phase pp on pp.project_id = t.project_id
  and pp.phase_id = '30000000-0000-0000-0000-000000000014';

-- Project A: three unresolved defects and one resolved. Project B: one resolved.
insert into public.defect (task_id, code, status) values
  ('f9100000-0000-0000-0000-0000000000a1', 'T11-01', 'open'),
  ('f9100000-0000-0000-0000-0000000000a1', 'T11-02', 'reported'),
  ('f9100000-0000-0000-0000-0000000000a1', 'T11-03', 'in_repair'),
  ('f9100000-0000-0000-0000-0000000000a1', 'T11-04', 'resolved'),
  ('f9100000-0000-0000-0000-0000000000b1', 'T11-05', 'resolved');

select is((select open_defects from public.project_summary
           where project_id = 'f9100000-0000-0000-0000-00000000000a'), 3::bigint,
  'open, reported and in repair count, resolved does not');
select is((select open_defects from public.project_summary
           where project_id = 'f9100000-0000-0000-0000-00000000000b'), 0::bigint,
  'a project with only resolved defects has none open');
select is((select open_defects from public.project_summary
           where project_id = 'f9100000-0000-0000-0000-00000000000c'), 0::bigint,
  'a project without tasks has none open');

set local role authenticated;
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select open_defects from public.project_summary
           where project_id = 'f9100000-0000-0000-0000-00000000000a'), 3::bigint,
  'engineer: sees the count of the own project');
select is((select count(*) from public.project_summary
           where project_id = 'f9100000-0000-0000-0000-00000000000b'), 0::bigint,
  'engineer: does not read the summary of a foreign project');

reset role;
select * from finish();
rollback;