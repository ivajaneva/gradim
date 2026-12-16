-- The task_by_apartment view follows the same access rules (#19).
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

-- Fixtures (rolled back): Liman 4 whole-building task (24 apartments),
-- Zlatibor floor task (1 apartment on the ground floor).
insert into public.task (id, project_phase_id, scope, activity)
select 'e0000000-0000-0000-0000-000000000001', id, 'building', 'Tiling'
from public.project_phase
where project_id = '40000000-0000-0000-0000-000000000001'
  and phase_id = '30000000-0000-0000-0000-000000000014';
insert into public.task (id, project_phase_id, scope, floor_id, activity)
select 'e0000000-0000-0000-0000-000000000002', id, 'floor',
  '50000000-0000-0000-0000-000000000020', 'Painting'
from public.project_phase
where project_id = '40000000-0000-0000-0000-000000000002'
  and phase_id = '30000000-0000-0000-0000-000000000013';

select ok(
  (select security_invoker from pg_catalog.pg_class c
   cross join lateral (
     select coalesce(bool_or(option = 'security_invoker=true'), false) as security_invoker
     from unnest(c.reloptions) as option
   ) as o
   where c.oid = 'public.task_by_apartment'::regclass),
  'task_by_apartment runs with the caller''s rights'
);

set local role authenticated;

set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is((select count(*) from public.task_by_apartment
           where task_id = 'e0000000-0000-0000-0000-000000000001'), 24::bigint,
  'director: Liman 4 task covers 24 apartments');
select is((select count(*) from public.task_by_apartment
           where task_id = 'e0000000-0000-0000-0000-000000000002'), 1::bigint,
  'director: Zlatibor task covers 1 apartment');

set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.task_by_apartment
           where task_id = 'e0000000-0000-0000-0000-000000000001'), 24::bigint,
  'engineer1: Liman 4 task');
select is((select count(*) from public.task_by_apartment
           where task_id = 'e0000000-0000-0000-0000-000000000002'), 0::bigint,
  'engineer1: no Zlatibor task');

set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is((select count(*) from public.task_by_apartment
           where task_id = 'e0000000-0000-0000-0000-000000000001'), 0::bigint,
  'engineer2: no Liman 4 task');
select is((select count(*) from public.task_by_apartment
           where task_id = 'e0000000-0000-0000-0000-000000000002'), 1::bigint,
  'engineer2: Zlatibor task');

reset role;
select * from finish();
rollback;
