-- Task completion and photo metadata (#24).
begin;
create extension if not exists pgtap with schema extensions;
select plan(34);

-- Keep identifiers available across role switches without relying on seed rows.
create temporary table fixture as
select gen_random_uuid() as company, gen_random_uuid() as other_company,
  gen_random_uuid() as site, gen_random_uuid() as other_site,
  gen_random_uuid() as foreign_site, gen_random_uuid() as phase,
  gen_random_uuid() as active, gen_random_uuid() as inactive,
  gen_random_uuid() as nonmember, gen_random_uuid() as foreign_phase,
  gen_random_uuid() as task, gen_random_uuid() as hidden_task,
  gen_random_uuid() as other_task, gen_random_uuid() as foreign_task,
  gen_random_uuid() as photo, gen_random_uuid() as other_photo;
grant select on fixture to authenticated, anon;

do $$
declare
  f fixture;
  engineer uuid := 'ee240010-0000-0000-0000-000000000001';
  director uuid := 'ee240010-0000-0000-0000-000000000002';
begin
  select * into f from fixture;
  insert into public.company (id, name) values
    (f.company, 'Task completion'), (f.other_company, 'Other company');
  insert into auth.users (id) values
    (engineer), (director), ('ee240010-0000-0000-0000-000000000003');
  insert into public.profile (id, company_id, full_name, role) values
    (engineer, f.company, 'Engineer', 'engineer'),
    (director, f.company, 'Director', 'director');
  insert into public.project (id, company_id, name, type) values
    (f.site, f.company, 'Member', 'house'),
    (f.other_site, f.company, 'Non-member', 'house'),
    (f.foreign_site, f.other_company, 'Foreign', 'house');
  insert into public.project_member (project_id, profile_id) values (f.site, engineer);

  -- Add independent phases after automatic default phase creation.
  insert into public.phase (id, name, sort_order, is_default) values
    (f.phase, 'Test phase', 101, true), (f.inactive, 'Disabled', 102, true);
  insert into public.project_phase (id, project_id, phase_id, sort_order, is_active) values
    (f.active, f.site, f.phase, 101, true),
    (f.inactive, f.site, f.inactive, 102, false),
    (f.nonmember, f.other_site, f.phase, 101, true),
    (f.foreign_phase, f.foreign_site, f.phase, 101, true);
  insert into public.task (id, project_phase_id, scope, activity) values
    (f.task, f.active, 'building', 'Paint'),
    (f.other_task, f.nonmember, 'building', 'Paint'),
    (f.foreign_task, f.foreign_phase, 'building', 'Paint');
  insert into public.task (id, project_phase_id, scope, activity, status, completed_at)
  values (f.hidden_task, f.inactive, 'building', 'Paint', 'completed', now() - interval '1 day');
end
$$;

select is((select completed_at from public.task where id = (select hidden_task from fixture)),
  now() - interval '1 day', 'explicit seed timestamp survives insertion');

-- Simulate a row that was completed before the migration.
alter table public.task disable trigger set_task_completion;
update public.task set status = 'completed' where id = (select task from fixture);
alter table public.task enable trigger set_task_completion;

set local role authenticated;
set local request.jwt.claims = '{"sub":"ee240010-0000-0000-0000-000000000001","role":"authenticated"}';

update public.task set completion_note = '  Inspected  ' where id in (select task from fixture union select hidden_task from fixture);
select ok((select completed_at is null and completion_note = 'Inspected'
  from public.task where id = (select task from fixture)), 'legacy completion date stays unknown');
select ok((select completed_at = now() - interval '1 day' and completion_note = 'Inspected'
  from public.task where id = (select hidden_task from fixture)), 'inactive phase: edit note without changing time');

update public.task set status = 'not_started' where id = (select hidden_task from fixture);
select ok((select completed_at is null and completion_note is null and status = 'not_started'
  from public.task where id = (select hidden_task from fixture)), 'reopening clears time and note');
update public.task set status = 'completed', completion_note = E' \t\n' where id = (select hidden_task from fixture);
select ok((select completed_at = now() and completion_note is null
  from public.task where id = (select hidden_task from fixture)), 'direct completion sets new time and normalizes blank note');

update public.task set status = 'in_progress' where id = (select task from fixture);
select ok((select status = 'in_progress' and completion_note is null
  from public.task where id = (select task from fixture)), 'completed to in progress');
update public.task set status = 'not_started', completion_note = 'Ignore' where id = (select task from fixture);
select ok((select status = 'not_started' and completion_note is null
  from public.task where id = (select task from fixture)), 'unfinished tasks cannot retain completion notes');
update public.task set status = 'in_progress' where id = (select task from fixture);
select is((select status from public.task where id = (select task from fixture)), 'in_progress', 'start task');
update public.task set status = 'completed', completion_note = ' Done ' where id = (select task from fixture);
select ok((select completed_at = now() and completion_note = 'Done'
  from public.task where id = (select task from fixture)), 'complete work in progress');

select ok((select v.created_at = t.created_at and v.completed_at = now()
    and v.completion_note = 'Done'
  from public.task_overview v join public.task t on t.id = v.task_id
  where v.task_id = (select task from fixture)), 'overview exposes completion details');
select is((select count(*) from public.task_overview
  where task_id in (select other_task from fixture union select foreign_task from fixture)),
  0::bigint, 'overview hides details outside engineer projects');

select throws_ok($$update public.task set status = 'bad' where id = (select task from fixture)$$,
  '23514', null, 'invalid status denied');
select throws_ok($$update public.task set completed_at = now()$$,
  '42501', null, 'cannot supply completion time');
select throws_ok($$update public.task set activity = 'Other'$$,
  '42501', null, 'cannot edit activity');

insert into public.photo (id, task_id, storage_path)
select photo, task, site || '/tasks/' || photo || '.jpg' from fixture;
select is((select author_id from public.photo where id = (select photo from fixture)),
  auth.uid(), 'engineer can read the inserted photo with automatic author');
select throws_ok($$insert into public.photo (id, task_id, storage_path)
  select other_photo, task, other_site || '/tasks/' || other_photo || '.jpg' from fixture$$,
  '42501', null, 'wrong project denied');
select throws_ok($$insert into public.photo (id, task_id, storage_path)
  select other_photo, task, site || '/tasks/' || photo || '.jpg' from fixture$$,
  '42501', null, 'wrong photo ID denied');
select throws_ok($$insert into public.photo (id, task_id, storage_path)
  select other_photo, task, site || '/defects/' || other_photo || '.jpg' from fixture$$,
  '42501', null, 'defect path denied');
select throws_ok($$insert into public.photo (id, task_id, storage_path)
  select other_photo, task, site || '/tasks/' || other_photo || '.png' from fixture$$,
  '42501', null, 'wrong extension denied');
select throws_ok($$insert into public.photo (id, task_id, storage_path)
  select other_photo, null, site || '/tasks/' || other_photo || '.jpg' from fixture$$,
  '42501', null, 'missing task denied');
select throws_ok($$insert into public.photo (id, task_id, storage_path)
  select other_photo, other_task, other_site || '/tasks/' || other_photo || '.jpg' from fixture$$,
  '42501', null, 'non-member project denied');
select throws_ok($$insert into public.photo (task_id, storage_path, author_id)
  select task, 'test', 'ee240010-0000-0000-0000-000000000002' from fixture$$,
  '42501', null, 'cannot supply author');
select throws_ok($$insert into public.photo (defect_id, storage_path) values (gen_random_uuid(), 'test')$$,
  '42501', null, 'defect inserts remain disabled');
select throws_ok($$update public.photo set storage_path = 'test'$$, '42501', null, 'no metadata updates');
select throws_ok($$delete from public.photo$$, '42501', null, 'no metadata deletion');

update public.task set status = 'completed' where id = (select other_task from fixture);
reset role;
select is((select status from public.task where id = (select other_task from fixture)),
  'not_started', 'engineer cannot update a non-member project');

set local role authenticated;
set local request.jwt.claims = '{"sub":"ee240010-0000-0000-0000-000000000002","role":"authenticated"}';
update public.task set status = 'completed' where id in (select other_task from fixture union select foreign_task from fixture);
select lives_ok($$insert into public.photo (id, task_id, storage_path)
  select other_photo, other_task, other_site || '/tasks/' || other_photo || '.jpg' from fixture$$,
  'director can add a company photo');
select throws_ok($$insert into public.photo (id, task_id, storage_path)
  select id, foreign_task, foreign_site || '/tasks/' || id || '.jpg'
  from fixture, gen_random_uuid() as id$$, '42501', null, 'foreign company photo denied');

set local request.jwt.claims = '{"sub":"ee240010-0000-0000-0000-000000000003","role":"authenticated"}';
update public.task set status = 'in_progress' where id = (select task from fixture);
select throws_ok($$insert into public.photo (id, task_id, storage_path)
  select id, task, site || '/tasks/' || id || '.jpg' from fixture, gen_random_uuid() as id$$,
  '42501', null, 'no profile: photo denied');

set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
select throws_ok($$update public.task set status = 'completed'$$, '42501', null, 'anonymous update denied');
select throws_ok($$insert into public.photo (task_id, storage_path) select task, 'test' from fixture$$,
  '42501', null, 'anonymous photo denied');

reset role;
select is((select status from public.task where id = (select task from fixture)),
  'completed', 'no profile: stored status unchanged');
select is((select status from public.task where id = (select other_task from fixture)),
  'completed', 'director updates own company');
select is((select status from public.task where id = (select foreign_task from fixture)),
  'not_started', 'director cannot update another company');

select * from finish();
rollback;
