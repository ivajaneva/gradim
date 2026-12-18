-- Reporting a defect, the defect list and defect details (#25).
begin;
create extension if not exists pgtap with schema extensions;
select plan(54);

-- Own test data (rolled back), independent of the seed rows.
create temporary table fixture as
select gen_random_uuid() as company, gen_random_uuid() as other_company,
  gen_random_uuid() as site, gen_random_uuid() as other_site,
  gen_random_uuid() as foreign_site, gen_random_uuid() as phase,
  gen_random_uuid() as site_phase, gen_random_uuid() as other_phase,
  gen_random_uuid() as foreign_phase,
  gen_random_uuid() as level_one, gen_random_uuid() as level_two,
  gen_random_uuid() as apt_one, gen_random_uuid() as apt_two,
  gen_random_uuid() as apt_three, gen_random_uuid() as room,
  gen_random_uuid() as contractor,
  gen_random_uuid() as apartments_task, gen_random_uuid() as floor_task,
  gen_random_uuid() as other_task, gen_random_uuid() as foreign_task,
  gen_random_uuid() as defect, gen_random_uuid() as photo,
  gen_random_uuid() as floor_defect, gen_random_uuid() as director_defect,
  gen_random_uuid() as rejected;
grant select on fixture to authenticated, anon;

do $$
declare
  f fixture;
  engineer uuid := 'ee250011-0000-0000-0000-000000000001';
  director uuid := 'ee250011-0000-0000-0000-000000000002';
begin
  select * into f from fixture;
  insert into public.company (id, name) values
    (f.company, 'Defects'), (f.other_company, 'Other company');
  insert into auth.users (id) values (engineer), (director);
  insert into public.profile (id, company_id, full_name, role) values
    (engineer, f.company, 'Engineer', 'engineer'),
    (director, f.company, 'Director', 'director');
  insert into public.project (id, company_id, name, type) values
    (f.site, f.company, 'Member', 'house'),
    (f.other_site, f.company, 'Non-member', 'house'),
    (f.foreign_site, f.other_company, 'Foreign', 'house');
  insert into public.project_member (project_id, profile_id) values (f.site, engineer);

  insert into public.phase (id, name, sort_order, is_default) values
    (f.phase, 'Defect test phase', 101, true);
  insert into public.project_phase (id, project_id, phase_id, sort_order, is_active) values
    (f.site_phase, f.site, f.phase, 101, true),
    (f.other_phase, f.other_site, f.phase, 101, true),
    (f.foreign_phase, f.foreign_site, f.phase, 101, true);
  insert into public.floor (id, project_id, label, sort_order) values
    (f.level_one, f.site, '1st floor', 1), (f.level_two, f.site, '2nd floor', 2);
  insert into public.apartment (id, floor_id, label) values
    (f.apt_one, f.level_one, '1'), (f.apt_two, f.level_one, '2'),
    (f.apt_three, f.level_two, '3');
  insert into public.room_type (id, name) values (f.room, 'Room ' || f.room);
  insert into public.contractor (id, company_id, name, phone) values
    (f.contractor, f.company, 'Tiler Ltd', '064 111 2222');

  insert into public.task (id, project_phase_id, scope, floor_id, room_type_id,
    contractor_id, activity) values
    (f.apartments_task, f.site_phase, 'apartments', null, f.room, f.contractor, 'Tiling'),
    (f.floor_task, f.site_phase, 'floor', f.level_one, null, null, 'Plaster'),
    (f.other_task, f.other_phase, 'building', null, null, null, 'Roof'),
    (f.foreign_task, f.foreign_phase, 'building', null, null, null, 'Foreign');
  insert into public.task_apartment (task_id, apartment_id) values
    (f.apartments_task, f.apt_one);
end
$$;

select ok(not pg_has_role('authenticated', 'gradim_defect_reporter', 'member')
  and not pg_has_role('anon', 'gradim_defect_reporter', 'member'),
  'clients cannot assume the RPC role');
select ok((select not rolcanlogin and not rolbypassrls and not rolsuper
           from pg_roles where rolname = 'gradim_defect_reporter'),
  'the RPC role cannot log in or bypass RLS');
select ok(not has_function_privilege('anon',
    'public.report_defect(uuid, uuid, text, text, uuid, date, uuid)', 'execute'),
  'anon cannot report defects');

set local role authenticated;
set local request.jwt.claims = '{"sub":"ee250011-0000-0000-0000-000000000001","role":"authenticated"}';

-- Engineer: a defect with a photo in the own project.
select is(
  (select public.report_defect(defect, apartments_task, '  Tiles are not level.  ',
     'high', apt_one, current_date + 5, photo) from fixture),
  (select defect from fixture), 'engineer: returns the defect id');
select results_eq(
  $$select contractor_id, room_type_id, reported_by, apartment_id, severity,
      status, note, due_date
    from public.defect where id = (select defect from fixture)$$,
  $$select contractor, room, 'ee250011-0000-0000-0000-000000000001'::uuid, apt_one,
      'high'::text, 'open'::text, 'Tiles are not level.'::text, current_date + 5
    from fixture$$,
  'contractor and room type come from the task, the note is trimmed');
select matches((select code from public.defect where id = (select defect from fixture)),
  '^GR-[0-9]{3,}$', 'the code is set automatically');
select results_eq(
  $$select new_status, entry, author_id from public.defect_event
    where defect_id = (select defect from fixture)$$,
  $$values ('open'::text, 'Defect reported.'::text,
    'ee250011-0000-0000-0000-000000000001'::uuid)$$,
  'the first history entry is open, written by the reporter');
select results_eq(
  $$select id, task_id, author_id, storage_path from public.photo
    where defect_id = (select defect from fixture)$$,
  $$select photo, null::uuid, 'ee250011-0000-0000-0000-000000000001'::uuid,
      site || '/defects/' || photo || '.jpg' from fixture$$,
  'the photo is saved with the defect path and the author');

-- A retry after a lost response saves nothing new.
select is(
  (select public.report_defect(defect, apartments_task, 'Tiles are not level.',
     'high', apt_one, current_date + 5, photo) from fixture),
  (select defect from fixture), 'retry: returns the same id');
select is((select count(*) from public.defect_event
           where defect_id = (select defect from fixture)), 1::bigint,
  'retry: no second history entry');

-- Floor task: any apartment on that floor, no photo, default severity.
select lives_ok(
  $$select public.report_defect(floor_defect, floor_task, 'Crack', p_apartment_id => apt_two)
    from fixture$$,
  'floor task: an apartment on the floor is accepted');
select results_eq(
  $$select severity, contractor_id, due_date from public.defect
    where id = (select floor_defect from fixture)$$,
  $$values ('medium'::text, null::uuid, null::date)$$,
  'floor task: default severity, no contractor');
select is_empty(
  $$select 1 from public.photo where defect_id = (select floor_defect from fixture)$$,
  'no photo row without a photo');
select isnt(
  (select code from public.defect where id = (select floor_defect from fixture)),
  (select code from public.defect where id = (select defect from fixture)),
  'every defect gets its own code');

-- Rejected reports save nothing.
select throws_ok(
  $$select public.report_defect(rejected, apartments_task, 'Wrong', p_apartment_id => apt_two)
    from fixture$$,
  '22023', null, 'apartment outside the apartments of the task');
select throws_ok(
  $$select public.report_defect(rejected, floor_task, 'Wrong', p_apartment_id => apt_three)
    from fixture$$,
  '22023', null, 'apartment on another floor');
select throws_ok(
  $$select public.report_defect(rejected, other_task, 'Not mine', p_photo_id => gen_random_uuid())
    from fixture$$,
  '42501', null, 'engineer: not in a project without membership');
select throws_ok(
  $$select public.report_defect(rejected, foreign_task, 'Foreign') from fixture$$,
  '42501', null, 'engineer: not in another company');
select throws_ok(
  $$select public.report_defect(rejected, apartments_task, '   ') from fixture$$,
  '22023', null, 'a description is required');
select throws_ok(
  $$select public.report_defect(rejected, apartments_task, 'Bad', 'urgent') from fixture$$,
  '22023', null, 'unknown severity');
select throws_ok(
  $$select public.report_defect(rejected, apartments_task, 'Late',
      p_due_date => current_date - 1) from fixture$$,
  '22023', null, 'due date in the past');
reset role;
select is_empty($$select 1 from public.defect where id = (select rejected from fixture)
  union all select 1 from public.defect_event where defect_id = (select rejected from fixture)
  union all select 1 from public.photo where defect_id = (select rejected from fixture)$$,
  'rejected reports leave no defect, history or photo');
set local role authenticated;

-- Direct writes are not possible.
select throws_ok(
  $$insert into public.defect (task_id, code) select apartments_task, 'X-1' from fixture$$,
  '42501', null, 'no direct defect insert');
select throws_ok(
  $$insert into public.defect_event (defect_id, new_status) select defect, 'resolved' from fixture$$,
  '42501', null, 'no direct history insert');
select throws_ok(
  $$insert into public.photo (id, defect_id, storage_path)
    select id, defect, site || '/defects/' || id || '.jpg' from fixture, gen_random_uuid() as id$$,
  '42501', null, 'no direct defect photo insert');
select throws_ok($$update public.defect set status = 'resolved'$$,
  '42501', null, 'no status changes yet');
select throws_ok($$select private.next_defect_code()$$,
  '42501', null, 'clients cannot draw codes');

-- defect_overview
select results_eq(
  $$select project_name, task_activity, apartment_label, contractor_name,
      contractor_phone, severity, status, is_overdue, photo_path
    from public.defect_overview where defect_id = (select defect from fixture)$$,
  $$select 'Member'::text, 'Tiling'::text, '1'::text, 'Tiler Ltd'::text,
      '064 111 2222'::text, 'high'::text, 'open'::text, false,
      site || '/defects/' || photo || '.jpg' from fixture$$,
  'the list row has the task, apartment, contractor and photo');

-- Director: any project of the company.
set local request.jwt.claims = '{"sub":"ee250011-0000-0000-0000-000000000002","role":"authenticated"}';
select lives_ok(
  $$select public.report_defect(director_defect, other_task, 'Roof leak') from fixture$$,
  'director: reports in a project without membership');
select throws_ok(
  $$select public.report_defect(defect, apartments_task, 'Steal the id') from fixture$$,
  '23505', null, 'another user cannot reuse a defect id');
select is(
  (select count(*) from public.defect_overview
   where project_id in (select site from fixture union all select other_site from fixture)),
  3::bigint, 'director: sees the defects of all company projects');

set local request.jwt.claims = '{"sub":"ee250011-0000-0000-0000-000000000001","role":"authenticated"}';
select is(
  array(select project_name from public.defect_overview
        where project_id in (select site from fixture union all select other_site from fixture)
        group by project_name),
  array['Member'], 'engineer: sees only own projects');

-- Overdue: a due date that has passed and is not resolved.
reset role;
update public.defect set due_date = current_date - 2
where id = (select floor_defect from fixture);
set local role authenticated;
select is((select is_overdue from public.defect_overview
           where defect_id = (select floor_defect from fixture)), true,
  'a passed due date is overdue');
reset role;
update public.defect set status = 'resolved' where id = (select floor_defect from fixture);
set local role authenticated;
select is((select is_overdue from public.defect_overview
           where defect_id = (select floor_defect from fixture)), false,
  'a resolved defect is never overdue');

-- Screen 13: status changes and history entries (engineer).
select lives_ok(
  $$select public.change_defect_status(defect, 'open', 'reported', ' Sent to Jovan ') from fixture$$,
  'engineer: open -> reported');
select results_eq(
  $$select new_status, entry, author_id from public.defect_event
    where defect_id = (select defect from fixture) and new_status = 'reported'$$,
  $$values ('reported'::text, 'Sent to Jovan'::text,
    'ee250011-0000-0000-0000-000000000001'::uuid)$$,
  'the status change is in the history with the author');
select throws_ok(
  $$select public.change_defect_status(defect, 'open', 'in_repair') from fixture$$,
  '40001', null, 'a change from a stale status is refused');
select is((select status from public.defect where id = (select defect from fixture)),
  'reported', 'a refused change leaves the status');
select is((select count(*) from public.defect_event
           where defect_id = (select defect from fixture)), 2::bigint,
  'a refused change writes no history');
select throws_ok(
  $$select public.change_defect_status(defect, 'reported', 'reported') from fixture$$,
  '22023', null, 'the same status is not a change');
select throws_ok(
  $$select public.change_defect_status(defect, 'reported', 'fixed') from fixture$$,
  '22023', null, 'unknown status');
select throws_ok(
  $$select public.change_defect_status(director_defect, 'open', 'reported') from fixture$$,
  '42501', null, 'engineer: not a defect of a project without membership');

select lives_ok(
  $$select public.add_defect_entry(defect, 'ee25e000-0000-0000-0000-000000000001', 'Comes on Tuesday') from fixture$$,
  'engineer: adds a note');
select lives_ok(
  $$select public.add_defect_entry(defect, 'ee25e000-0000-0000-0000-000000000001', 'Comes on Tuesday') from fixture$$,
  'retry of the same note');
select is((select count(*) from public.defect_event where entry = 'Comes on Tuesday'),
  1::bigint, 'a retried note is saved once');
select results_eq(
  $$select new_status, author_id from public.defect_event
    where defect_id = (select defect from fixture) and entry = 'Comes on Tuesday'$$,
  $$values (null::text, 'ee250011-0000-0000-0000-000000000001'::uuid)$$,
  'a note has no status and has the author');
select lives_ok(
  $$select public.add_defect_entry(defect, rejected, null, true) from fixture$$,
  'engineer: adds a repair photo');
select lives_ok(
  $$select public.add_defect_entry(defect, rejected, null, true) from fixture$$,
  'retry of the same photo');
select results_eq(
  $$select storage_path, (select count(*) from public.defect_event
      where defect_id = (select defect from fixture) and entry = 'Photo added.')
    from public.photo where id = (select rejected from fixture)$$,
  $$select site || '/defects/' || rejected || '.jpg', 1::bigint from fixture$$,
  'the photo is saved once, with one history entry');
select throws_ok(
  $$select public.add_defect_entry(defect, 'ee25e000-0000-0000-0000-000000000002', '  ') from fixture$$,
  '22023', null, 'an empty entry is refused');
select throws_ok(
  $$select public.add_defect_entry(director_defect, 'ee25e000-0000-0000-0000-000000000003', 'Not mine') from fixture$$,
  '42501', null, 'engineer: no entries on a defect of another project');

set local role anon;
select throws_ok('select * from public.defect_overview', '42501', null,
  'not signed in: no access to the list');
select throws_ok(
  $$select public.report_defect(gen_random_uuid(), gen_random_uuid(), 'x')$$,
  '42501', null, 'not signed in: cannot report');

reset role;
select is((select pg_get_expr(d.adbin, d.adrelid)
   from pg_catalog.pg_attrdef d
   join pg_catalog.pg_attribute a on a.attrelid = d.adrelid and a.attnum = d.adnum
   where d.adrelid = 'public.defect'::regclass and a.attname = 'code'),
  'private.next_defect_code()', 'defect.code has the automatic default');

select * from finish();
rollback;
