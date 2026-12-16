-- Default phases and copying them to a new project (#10).
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

-- The catalogue
select is((select count(*) from public.phase where is_default), 22::bigint,
  'exactly 22 default phases');
select is(
  array(select sort_order from public.phase where is_default order by sort_order),
  array(select generate_series(1, 22)),
  'default phases are numbered 1 to 22');
select is(
  array(select name from public.phase where is_default order by sort_order),
  array[
    'Site survey and setting out', 'Excavation', 'Structural shell', 'Roofing',
    'Exterior windows and doors', 'Plumbing (first fix)', 'Electrical (first fix)',
    'Plastering', 'Facade', 'Drywall', 'Skim coating', 'Floor screed', 'Painting',
    'Tiling', 'Plumbing (second fix)', 'Electrical (second fix)', 'Railings',
    'Flooring', 'Interior doors', 'Landscaping', 'Installation testing',
    'Technical inspection and occupancy permit'
  ],
  'default phases in the right order');

-- Seed projects got their phases from the trigger
select is((select count(*) from public.project_phase
           where project_id = '40000000-0000-0000-0000-000000000001'), 22::bigint,
  'Liman 4 has 22 phases');

-- A new project (rolled back)
insert into public.project (id, company_id, name, type) values
  ('f0000000-0000-0000-0000-000000000010', '10000000-0000-0000-0000-000000000001',
   'New project', 'house');

select is((select count(*) from public.project_phase
           where project_id = 'f0000000-0000-0000-0000-000000000010'), 22::bigint,
  'new project gets all 22 phases');
select is(
  array(select phase_id from public.project_phase
        where project_id = 'f0000000-0000-0000-0000-000000000010' order by sort_order),
  array(select id from public.phase where is_default order by sort_order),
  'new project keeps the default order');

-- Engineer cannot change the catalogue
set local role authenticated;
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000002", "role": "authenticated"}';

select throws_ok(
  $$insert into public.phase (name, sort_order, is_default) values ('New', 23, true)$$,
  '42501', null, 'engineer: cannot add a phase');
select throws_ok(
  $$update public.phase set name = 'Renamed'$$,
  '42501', null, 'engineer: cannot rename phases');
select throws_ok(
  $$delete from public.phase$$,
  '42501', null, 'engineer: cannot delete phases');

reset role;
select * from finish();
rollback;
