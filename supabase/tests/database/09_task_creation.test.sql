-- Task creation and quick contractor entry (#23).
begin;
create extension if not exists pgtap with schema extensions;
select plan(49);

-- Keep identifiers available across role switches without relying on seed rows.
create temporary table fixture as
select gen_random_uuid() as company, gen_random_uuid() as other_company,
  gen_random_uuid() as site, gen_random_uuid() as other_site,
  gen_random_uuid() as foreign_site, gen_random_uuid() as phase,
  gen_random_uuid() as active, gen_random_uuid() as inactive,
  gen_random_uuid() as nonmember, gen_random_uuid() as foreign_phase,
  gen_random_uuid() as level_one, gen_random_uuid() as level_two,
  gen_random_uuid() as other_floor, gen_random_uuid() as apt_one,
  gen_random_uuid() as apt_two, gen_random_uuid() as other_apt,
  gen_random_uuid() as room, gen_random_uuid() as foreign_contractor;
grant select on fixture to authenticated, anon;

do $$
declare
  f fixture;
  engineer uuid := 'ee230009-0000-0000-0000-000000000001';
  director uuid := 'ee230009-0000-0000-0000-000000000002';
begin
  select * into f from fixture;
  insert into public.company (id, name) values
    (f.company, 'Task creation'), (f.other_company, 'Other company');
  insert into auth.users (id) values
    (engineer), (director), ('ee230009-0000-0000-0000-000000000003');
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
  insert into public.floor (id, project_id, label, sort_order) values
    (f.level_one, f.site, '1st floor', 1), (f.level_two, f.site, '2nd floor', 2),
    (f.other_floor, f.other_site, 'Other floor', 1);
  insert into public.apartment (id, floor_id, label) values
    (f.apt_one, f.level_one, '9'), (f.apt_two, f.level_two, '12'),
    (f.other_apt, f.other_floor, '1');
  insert into public.room_type (id, name) values (f.room, 'Room ' || f.room);
  insert into public.contractor (id, company_id, name) values
    (f.foreign_contractor, f.other_company, 'Foreign contractor');
end
$$;

select ok(not pg_has_role('authenticated', 'gradim_task_creator', 'member')
  and not pg_has_role('anon', 'gradim_task_creator', 'member'),
  'clients cannot assume the RPC role');
select ok((select not rolcanlogin and not rolbypassrls and not rolsuper
           from pg_roles where rolname = 'gradim_task_creator'),
  'the RPC role cannot log in or bypass RLS');
select is(
  array(select column_name::text from information_schema.columns
        where table_schema = 'public' and table_name = 'contractor'
          and has_column_privilege('authenticated', 'public.contractor', column_name, 'INSERT')
        order by column_name),
  array['name', 'phone', 'trade'], 'only the short form contractor fields are writable');

set local role authenticated;
set local request.jwt.claims = '{"sub":"ee230009-0000-0000-0000-000000000001","role":"authenticated"}';

insert into public.contractor (name, phone, trade) values ('Alex', '123', 'Tiling');
select is((select company_id from public.contractor where name = 'Alex'),
  (select company from fixture), 'engineer: contractor defaults to own company');
select is_empty('select id from public.contractor where name = ''Foreign contractor''',
  'foreign contractor is hidden');

-- Capture the returned IDs and verify persisted values through the normal read policies.
select set_config('test.building', public.create_task(active, '  Painting  ', 'building')::text, true)
from fixture;
select ok(exists (
  select 1 from public.task t, fixture f
  where t.id = current_setting('test.building')::uuid and t.project_phase_id = f.active
    and t.activity = 'Painting' and t.status = 'not_started' and t.scope = 'building'
    and t.floor_id is null and t.room_type_id is null and t.contractor_id is null
    and t.due_date is null and t.agreed_price is null
), 'building: returns the new task ID and accepts omitted optional fields');

select set_config('test.floor', public.create_task(active, 'Painting', 'floor', level_one)::text, true)
from fixture;
select is((select title from public.task_overview where task_id = current_setting('test.floor')::uuid),
  '1st floor – Painting', 'floor: task is visible with its floor title');

select set_config('test.apartments', public.create_task(active, 'Tiling', 'apartments',
  null, array[apt_two, apt_one], room, (select id from public.contractor where name = 'Alex'),
  1234.50, current_date + 3)::text, true) from fixture;
select ok(exists (
  select 1 from public.task_overview t, fixture f
  where t.task_id = current_setting('test.apartments')::uuid
    and t.apartment_labels = array['9', '12'] and t.room_type_id = f.room
    and t.contractor_name = 'Alex' and t.contractor_trade = 'Tiling' and t.contractor_phone = '123'
    and t.agreed_price = 1234.50 and t.due_date = current_date + 3
), 'apartments: links across floors, selected contractor, room, price and date are preserved');
select is((select count(*) from public.task_apartment), 2::bigint,
  'only the apartment task creates links');

-- Check the RPC owner's policies independently of the function's validation.
reset role;
-- Test-only access to pgTAP, rolled back with the fixtures.
grant usage on schema extensions to gradim_task_creator;
grant select on fixture to gradim_task_creator;
set local role gradim_task_creator;
select throws_ok(
  $$insert into public.task (project_phase_id, activity, scope)
    select nonmember, 'Test', 'building' from fixture$$,
  '42501', null, 'RPC role: task policy denies an inaccessible project');
select throws_ok(
  $$insert into public.task_apartment (task_id, apartment_id)
    select current_setting('test.building')::uuid, apt_one from fixture$$,
  '42501', null, 'RPC role: link policy denies a building task');
select throws_ok(
  $$update public.project_phase set is_active = false where id = (select active from fixture)$$,
  '42501', null, 'RPC role: the phase lock does not permit changing a phase');
reset role;
set local role authenticated;

select throws_ok(
  $$insert into public.contractor (name) values (E' \t\n')$$,
  '42501', null, 'blank contractor name is rejected');
select throws_ok(
  $$insert into public.contractor (name, company_id) select 'Other', other_company from fixture$$,
  '42501', null, 'cannot choose another company');
select throws_ok(
  $$insert into public.task (project_phase_id, activity, scope)
    select active, 'Test', 'building' from fixture$$,
  '42501', null, 'direct task inserts are forbidden');
select throws_ok(
  $$insert into public.task_apartment (task_id, apartment_id)
    select current_setting('test.building')::uuid, apt_one from fixture$$,
  '42501', null, 'direct apartment links are forbidden');
select throws_ok(
  $$select public.create_task(nonmember, 'Test', 'building') from fixture$$,
  '42501', null, 'engineer: non-member project denied');
select throws_ok(
  $$select public.create_task(inactive, 'Test', 'building') from fixture$$,
  '42501', null, 'inactive phase denied');
select throws_ok(
  $$select public.create_task(gen_random_uuid(), 'Test', 'building') from fixture$$,
  '42501', null, 'unknown phase denied');
select throws_ok(
  $$select public.create_task(active, 'Test', 'building', p_contractor_id => foreign_contractor) from fixture$$,
  '42501', null, 'foreign contractor denied');
select throws_ok(
  $$select public.create_task(active, null, 'building') from fixture$$,
  '22023', null, 'missing activity is rejected');
select throws_ok(
  $$select public.create_task(active, E' \t\n', 'building') from fixture$$,
  '22023', null, 'whitespace-only activity is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', null) from fixture$$,
  '22023', null, 'null scope is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'room') from fixture$$,
  '22023', null, 'unknown scope is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'floor') from fixture$$,
  '22023', null, 'missing floor is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'building', level_one) from fixture$$,
  '22023', null, 'floor on building scope is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'apartments', level_one, array[apt_one]) from fixture$$,
  '22023', null, 'floor on apartment scope is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'floor', level_one, array[apt_one]) from fixture$$,
  '22023', null, 'apartment on floor scope is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'building', null, array[apt_one]) from fixture$$,
  '22023', null, 'apartment on building scope is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'apartments') from fixture$$,
  '22023', null, 'empty apartment selection is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'apartments', null, null) from fixture$$,
  '22023', null, 'null apartment selection is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'apartments', null, array[apt_one, apt_one]) from fixture$$,
  '22023', null, 'duplicate apartment is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'apartments', null, array[apt_one, null]) from fixture$$,
  '22023', null, 'null apartment ID is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'building', p_agreed_price => -0.001) from fixture$$,
  '22023', null, 'negative price before rounding is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'building', p_agreed_price => 'NaN') from fixture$$,
  '22023', null, 'non-finite price is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'building', p_room_type_id => gen_random_uuid()) from fixture$$,
  '23503', null, 'unknown room type is rejected');

set local request.jwt.claims = '{"sub":"ee230009-0000-0000-0000-000000000002","role":"authenticated"}';
select lives_ok(
  $$select public.create_task(nonmember, 'Director task', 'building') from fixture$$,
  'director: own company project needs no membership');
reset role;
set local role gradim_task_creator;
select throws_ok(
  $$insert into public.task_apartment (task_id, apartment_id)
    select current_setting('test.apartments')::uuid, other_apt from fixture$$,
  '42501', null, 'RPC role: link policy rejects a different accessible project');
reset role;
set local role authenticated;
insert into public.contractor (name) values ('Name only');
select ok(exists (
  select 1 from public.contractor c, fixture f
  where c.company_id = f.company and c.name = 'Name only' and c.trade is null and c.phone is null
), 'director: phone and trade are optional');
select throws_ok(
  $$select public.create_task(foreign_phase, 'Test', 'building') from fixture$$,
  '42501', null, 'director: foreign project denied');
select throws_ok(
  $$select public.create_task(active, 'Test', 'floor', other_floor) from fixture$$,
  '22023', null, 'a visible floor from a different project is rejected');
select throws_ok(
  $$select public.create_task(active, 'Test', 'apartments', null, array[apt_one, other_apt]) from fixture$$,
  '22023', null, 'mixed projects fail after inserting the valid link');

set local request.jwt.claims = '{"sub":"ee230009-0000-0000-0000-000000000003","role":"authenticated"}';
select throws_ok(
  $$select public.create_task(active, 'Test', 'building') from fixture$$,
  '42501', null, 'no profile: task denied');
select throws_ok(
  $$insert into public.contractor (name) values ('No profile')$$,
  '42501', null, 'no profile: contractor denied');

set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
select throws_ok(
  $$select public.create_task(active, 'Test', 'building') from fixture$$,
  '42501', null, 'anonymous: RPC denied');
select throws_ok(
  $$insert into public.contractor (name) values ('Anonymous')$$,
  '42501', null, 'anonymous: contractor denied');

-- Inspect all fixture projects as owner, including rows hidden by RLS.
reset role;
select is((select count(*) from public.task t, fixture f
           where t.project_phase_id in (f.active, f.inactive, f.nonmember, f.foreign_phase)),
  4::bigint, 'only the four successful tasks remain after all failures');
select is((select count(*) from public.task_apartment ta, fixture f
           where ta.apartment_id in (f.apt_one, f.apt_two, f.other_apt)),
  2::bigint, 'failed calls leave no partial apartment links');
select is((select count(*) from public.contractor c, fixture f
           where c.company_id in (f.company, f.other_company)),
  3::bigint, 'only the fixture contractor and two successful creations remain');

select * from finish();
rollback;
