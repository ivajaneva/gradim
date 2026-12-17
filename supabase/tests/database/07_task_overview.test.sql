-- Task titles, deadlines and caller access (#22).
begin;
create extension if not exists pgtap with schema extensions;
select plan(17);

-- Independent of seed tasks and of the number of default phases.
do $$
declare
  company uuid := gen_random_uuid();
  other_company uuid := gen_random_uuid();
  engineer uuid := 'ee220000-0000-0000-0000-000000000001';
  director uuid := 'ee220000-0000-0000-0000-000000000002';
  site uuid := 'aa220000-0000-0000-0000-000000000001';
  other_site uuid := 'aa220000-0000-0000-0000-000000000002';
  foreign_site uuid := 'aa220000-0000-0000-0000-000000000003';
  phase uuid := gen_random_uuid();
  site_phase uuid;
  level_id uuid := gen_random_uuid();
  foreign_level uuid := gen_random_uuid();
  bathroom uuid;
  kitchen uuid;
  hallway uuid;
  painter uuid := gen_random_uuid();
  foreign_painter uuid := gen_random_uuid();
begin
  insert into public.company (id, name) values
    (company, 'Overview'), (other_company, 'Other company');
  insert into auth.users (id) values
    (engineer), (director), ('ee220000-0000-0000-0000-000000000003');
  insert into public.profile (id, company_id, full_name, role) values
    (engineer, company, 'Engineer', 'engineer'),
    (director, company, 'Director', 'director');
  insert into public.project (id, company_id, name, type) values
    (site, company, 'Member project', 'house'),
    (other_site, company, 'Non-member project', 'house'),
    (foreign_site, other_company, 'Other company project', 'house');
  insert into public.project_member (project_id, profile_id) values (site, engineer);

  -- Add our phase after project creation so the #10 trigger cannot pre-create it.
  insert into public.phase (id, name, sort_order, is_default)
  values (phase, 'Excavation', 101, true);
  insert into public.project_phase (project_id, phase_id, sort_order, is_active)
  values (site, phase, 101, false) returning id into site_phase;
  insert into public.project_phase (project_id, phase_id, sort_order) values
    (other_site, phase, 101), (foreign_site, phase, 101);
  insert into public.task (project_phase_id, scope, activity)
  select id, 'building', 'Outside member project'
  from public.project_phase where phase_id = phase and project_id <> site;

  insert into public.floor (id, project_id, label, sort_order) values
    (level_id, site, '2nd floor', 2), (foreign_level, foreign_site, 'Hidden', 1);
  insert into public.apartment (floor_id, label)
  select level_id, n::text from generate_series(13, 9, -1) as n;
  insert into public.apartment (floor_id, label) values (foreign_level, 'Hidden');
  insert into public.room_type (name) values ('Bathroom'), ('Kitchen'), ('Hallway')
  on conflict (name) do nothing;
  select id into bathroom from public.room_type where name = 'Bathroom';
  select id into kitchen from public.room_type where name = 'Kitchen';
  select id into hallway from public.room_type where name = 'Hallway';
  insert into public.contractor (id, company_id, name, trade, phone) values
    (painter, company, 'Ana', 'Painting', '123'),
    (foreign_painter, other_company, 'Hidden', 'Hidden', '456');

  insert into public.task (id, project_phase_id, scope, room_type_id, activity) values
    ('bb220000-0000-0000-0000-000000000001', site_phase, 'apartments', bathroom, 'Tiling'),
    ('bb220000-0000-0000-0000-000000000002', site_phase, 'apartments', kitchen, 'Installation'),
    ('bb220000-0000-0000-0000-000000000003', site_phase, 'apartments', bathroom, 'Tiling'),
    ('bb220000-0000-0000-0000-000000000004', site_phase, 'apartments', null, 'Painting'),
    ('bb220000-0000-0000-0000-000000000005', site_phase, 'apartments', bathroom, 'Tiling'),
    ('bb220000-0000-0000-0000-000000000006', site_phase, 'apartments', null, 'Inspection'),
    ('bb220000-0000-0000-0000-000000000007', site_phase, 'apartments', bathroom, 'Tiling'),
    ('bb220000-0000-0000-0000-000000000008', site_phase, 'apartments', null, 'Painting'),
    ('bb220000-0000-0000-0000-000000000009', site_phase, 'apartments', null, 'Painting'),
    ('bb220000-0000-0000-0000-000000000010', site_phase, 'building', null, 'Excavation');
  insert into public.task_apartment (task_id, apartment_id)
  select t.id, a.id
  from public.task t
  join public.apartment a on a.floor_id = level_id
  where t.project_phase_id = site_phase and (
    (t.id in ('bb220000-0000-0000-0000-000000000001', 'bb220000-0000-0000-0000-000000000008')
      and a.label = '12')
    or (t.id = 'bb220000-0000-0000-0000-000000000002' and a.label in ('12', '13'))
    or (t.id = 'bb220000-0000-0000-0000-000000000003' and a.label in ('11', '12', '13'))
    or (t.id = 'bb220000-0000-0000-0000-000000000004' and a.label <> '9')
    or t.id in ('bb220000-0000-0000-0000-000000000005', 'bb220000-0000-0000-0000-000000000009')
  );
  insert into public.task (project_phase_id, scope, floor_id, room_type_id,
    contractor_id, activity, status, due_date, agreed_price) values
    (site_phase, 'floor', level_id, hallway, painter, 'Painting', 'in_progress', current_date - 1, 150),
    (site_phase, 'floor', level_id, null, null, 'Painting', 'not_started', current_date, null),
    (site_phase, 'building', null, bathroom, null, 'Tiling', 'not_started', current_date + 1, null),
    (site_phase, 'building', null, null, null, 'Finish coat', 'completed', current_date - 1, null);

  -- The schema allows inconsistent links. Hidden rows must not supply labels or contact details.
  insert into public.task_apartment (task_id, apartment_id)
  select 'bb220000-0000-0000-0000-000000000001', id
  from public.apartment where floor_id = foreign_level;
  insert into public.task (project_phase_id, scope, floor_id, contractor_id, activity)
  values (site_phase, 'floor', foreign_level, foreign_painter, 'Hidden details');
end
$$;

select ok((select 'security_invoker=true' = any(reloptions)
           from pg_class where oid = 'public.task_overview'::regclass),
  'task_overview runs with the caller''s rights');
select is(
  array(select grantee || ':' || privilege_type
        from information_schema.table_privileges
        where table_schema = 'public' and table_name = 'task_overview'
          and grantee in ('PUBLIC', 'anon', 'authenticated')),
  array['authenticated:SELECT'], 'only authenticated has read access among application roles');

select is((select attname::text from pg_attribute
           where attrelid = 'public.task_overview'::regclass and attnum = 20),
  'apartment_labels', 'apartment_labels follows the original 19 columns');

set local role authenticated;
set local request.jwt.claims = '{"sub":"ee220000-0000-0000-0000-000000000001","role":"authenticated"}';

select is(
  array(select distinct project_id from public.task_overview),
  array['aa220000-0000-0000-0000-000000000001'::uuid],
  'engineer: only the member project is visible');
select ok((select count(*) = 15 and count(distinct task_id) = 15 from public.task_overview),
  'one row per fixture task, including inactive phases and multi-apartment tasks');
select is(
  array(select title from public.task_overview where scope = 'apartments' order by task_id),
  array['Apartment 12 · Bathroom – Tiling',
        'Apartments 12, 13 · Kitchen – Installation',
        '3 apartments · Bathroom – Tiling',
        '4 apartments – Painting',
        '5 apartments · Bathroom – Tiling',
        'Apartments not specified – Inspection',
        'Apartments not specified – Tiling',
        'Apartment 12 – Painting',
        '5 apartments – Painting'],
  'apartment titles use visible labels, counts and an explicit missing-apartments fallback');
select is((select apartment_labels from public.task_overview
           where task_id = 'bb220000-0000-0000-0000-000000000001'),
  array['12'], 'explicit labels exclude the inaccessible apartment');
select is((select apartment_labels from public.task_overview
           where task_id = 'bb220000-0000-0000-0000-000000000005'),
  array['9','10','11','12','13'], 'count-based titles retain all labels in numeric order');
select ok((select bool_and(apartment_labels is not distinct from '{}'::text[])
           from public.task_overview where scope <> 'apartments'
             or task_id in ('bb220000-0000-0000-0000-000000000006', 'bb220000-0000-0000-0000-000000000007')),
  'floor, building and unassigned tasks have empty label arrays');
select results_eq(
  $$select phase_name, title from public.task_overview where activity = 'Excavation'$$,
  $$values ('Excavation', 'Entire building – Excavation')$$,
  'phase name stays separate even when it matches the activity');
select results_eq(
  $$select title, is_overdue from public.task_overview
    where due_date is not null order by due_date, status$$,
  $$values ('Entire building – Finish coat', false),
           ('2nd floor · Hallway – Painting', true),
           ('2nd floor – Painting', false),
           ('Entire building · Bathroom – Tiling', false)$$,
  'floor and building titles; completed, late, due today and future deadlines');
select ok((select bool_and(is_overdue is false and contractor_id is null
                           and room_type_id is null and agreed_price is null)
           from public.task_overview where task_id = 'bb220000-0000-0000-0000-000000000006'),
  'a task without optional details or deadline is present and not overdue');
select results_eq(
  $$select contractor_name, contractor_trade, contractor_phone, agreed_price
    from public.task_overview where is_overdue$$,
  $$values ('Ana', 'Painting', '123', 150::numeric)$$,
  'contractor and price are preserved');
select ok((select floor_id is null and floor_label is null and contractor_id is null
             and contractor_name is null and contractor_trade is null and contractor_phone is null
             and title = 'Hidden details'
           from public.task_overview where activity = 'Hidden details'),
  'inaccessible joins expose no details and do not remove the task');

set local request.jwt.claims = '{"sub":"ee220000-0000-0000-0000-000000000002","role":"authenticated"}';
select is(
  array(select distinct project_id from public.task_overview order by project_id),
  array['aa220000-0000-0000-0000-000000000001'::uuid, 'aa220000-0000-0000-0000-000000000002'::uuid],
  'director: both own-company projects and no foreign project');

set local request.jwt.claims = '{"sub":"ee220000-0000-0000-0000-000000000003","role":"authenticated"}';
select is_empty('select task_id from public.task_overview', 'no profile: no tasks');
set local role anon;
select throws_ok('select task_id from public.task_overview', '42501', null,
  'anon: cannot read the view');

reset role;
select * from finish();
rollback;
