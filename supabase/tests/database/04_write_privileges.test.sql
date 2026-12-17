-- Signed-in users only read until a feature issue grants a write (#19).
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

select is(
  array(
    select distinct table_name::text
    from information_schema.role_table_grants
    where grantee = 'authenticated'
      and table_schema = 'public'
      and privilege_type <> 'SELECT'
    order by 1
  ),
  '{}'::text[],
  'authenticated has no table-wide write privileges'
);

select is(
  array(
    select c.relname::text
    from pg_catalog.pg_class c
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind in ('r', 'v')
      and not has_table_privilege('authenticated', c.oid, 'select')
    order by 1
  ),
  '{}'::text[],
  'authenticated can still select from every public table and view (RLS decides the rows)'
);

select is(
  (select pg_get_expr(d.adbin, d.adrelid)
   from pg_catalog.pg_attrdef d
   join pg_catalog.pg_attribute a on a.attrelid = d.adrelid and a.attnum = d.adnum
   where d.adrelid = 'public.contractor'::regclass and a.attname = 'company_id'),
  'private.current_company_id()',
  'contractor.company_id defaults to the signed-in user''s company'
);

set local role authenticated;

set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok(
  $$insert into public.project (company_id, name, type)
    values ('10000000-0000-0000-0000-000000000001', 'New', 'house')$$,
  '42501', null, 'engineer1: cannot insert a project');
select throws_ok(
  $$update public.task set agreed_price = 100$$,
  '42501', null, 'engineer1: cannot change agreed prices');
select throws_ok(
  $$update public.project_phase set sort_order = sort_order + 1
    where project_id = '40000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'engineer1: cannot change the project phase sort order');
select throws_ok(
  $$delete from public.project_member$$,
  '42501', null, 'engineer1: cannot delete project members');

set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select throws_ok(
  $$update public.project set name = 'Renamed'$$,
  '42501', null, 'director: cannot update projects yet');
select throws_ok(
  $$insert into public.contractor (name, company_id)
    values ('New contractor', '10000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'director: cannot override the contractor company (#23)');

reset role;
select * from finish();
rollback;
