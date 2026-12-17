-- Project phase activation and deactivation (#22).
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

do $$
declare
  company uuid := gen_random_uuid();
  other_company uuid := gen_random_uuid();
  engineer uuid := 'ee220008-0000-0000-0000-000000000001';
  director uuid := 'ee220008-0000-0000-0000-000000000002';
  site uuid := gen_random_uuid();
  other_site uuid := gen_random_uuid();
  foreign_site uuid := gen_random_uuid();
  phase uuid := gen_random_uuid();
  original_task public.task;
begin
  insert into public.company (id, name) values
    (company, 'Phase activation'), (other_company, 'Other company');
  insert into auth.users (id) values
    (engineer), (director), ('ee220008-0000-0000-0000-000000000003');
  insert into public.profile (id, company_id, full_name, role) values
    (engineer, company, 'Engineer', 'engineer'),
    (director, company, 'Director', 'director');
  insert into public.project (id, company_id, name, type) values
    (site, company, 'Member project', 'house'),
    (other_site, company, 'Non-member project', 'house'),
    (foreign_site, other_company, 'Other company project', 'house');
  insert into public.project_member (project_id, profile_id) values (site, engineer);

  -- Create the fixture phase after the projects so #10 cannot copy it.
  insert into public.phase (id, name, sort_order, is_default)
  values (phase, 'Test phase', 101, true);
  insert into public.project_phase (id, project_id, phase_id, sort_order) values
    ('aa220008-0000-0000-0000-000000000001', site, phase, 101),
    ('aa220008-0000-0000-0000-000000000002', other_site, phase, 101),
    ('aa220008-0000-0000-0000-000000000003', foreign_site, phase, 101);

  -- Save the entire task for comparison after deactivation.
  insert into public.task (project_phase_id, scope, activity, status, due_date, agreed_price)
  values ('aa220008-0000-0000-0000-000000000001', 'building', 'Painting', 'in_progress',
          current_date + 1, 150)
  returning * into original_task;
  perform set_config('test.original_task', to_jsonb(original_task)::text, true);
end
$$;

select is(
  array(select column_name::text from information_schema.columns
        where table_schema = 'public' and table_name = 'project_phase'
          and has_column_privilege('authenticated', 'public.project_phase', column_name, 'UPDATE')),
  array['is_active'], 'authenticated can update only is_active');

set local role authenticated;
set local request.jwt.claims = '{"sub":"ee220008-0000-0000-0000-000000000001","role":"authenticated"}';
update public.project_phase set is_active = false
where id in ('aa220008-0000-0000-0000-000000000001', 'aa220008-0000-0000-0000-000000000002');

-- Check stored values as the owner, including rows hidden from the caller.
reset role;
select is((select is_active from public.project_phase where id = 'aa220008-0000-0000-0000-000000000001'),
  false, 'engineer: deactivates a member project phase');
select is((select is_active from public.project_phase where id = 'aa220008-0000-0000-0000-000000000002'),
  true, 'engineer: non-member project phase stays active');
select is((select to_jsonb(t) from public.task t
           where project_phase_id = 'aa220008-0000-0000-0000-000000000001'),
  current_setting('test.original_task')::jsonb, 'deactivation preserves the entire task');

set local role authenticated;
update public.project_phase set is_active = true where id = 'aa220008-0000-0000-0000-000000000001';
select is((select is_active from public.project_phase where id = 'aa220008-0000-0000-0000-000000000001'),
  true, 'engineer: reactivates a member project phase');

select throws_ok(
  $$update public.project_phase set sort_order = 2 where id = 'aa220008-0000-0000-0000-000000000001'$$,
  '42501', null, 'cannot update sort_order');
select throws_ok(
  $$update public.project_phase set project_id = project_id where id = 'aa220008-0000-0000-0000-000000000001'$$,
  '42501', null, 'cannot update project_id');
select throws_ok(
  $$update public.project_phase set phase_id = phase_id where id = 'aa220008-0000-0000-0000-000000000001'$$,
  '42501', null, 'cannot update phase_id');

set local request.jwt.claims = '{"sub":"ee220008-0000-0000-0000-000000000002","role":"authenticated"}';
update public.project_phase set is_active = false
where id in ('aa220008-0000-0000-0000-000000000002', 'aa220008-0000-0000-0000-000000000003');
reset role;
select is((select is_active from public.project_phase where id = 'aa220008-0000-0000-0000-000000000002'),
  false, 'director: deactivates an own-company phase without membership');
select is((select is_active from public.project_phase where id = 'aa220008-0000-0000-0000-000000000003'),
  true, 'director: foreign-company phase stays active');

set local role authenticated;
update public.project_phase set is_active = true where id = 'aa220008-0000-0000-0000-000000000002';
select is((select is_active from public.project_phase where id = 'aa220008-0000-0000-0000-000000000002'),
  true, 'director: reactivates an own-company phase');

set local request.jwt.claims = '{"sub":"ee220008-0000-0000-0000-000000000003","role":"authenticated"}';
update public.project_phase set is_active = false where id = 'aa220008-0000-0000-0000-000000000001';
reset role;
select is((select is_active from public.project_phase where id = 'aa220008-0000-0000-0000-000000000001'),
  true, 'no profile: phase stays active');

set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
select throws_ok(
  $$update public.project_phase set is_active = false where id = 'aa220008-0000-0000-0000-000000000001'$$,
  '42501', null, 'anon: cannot update phases');

reset role;
select * from finish();
rollback;
