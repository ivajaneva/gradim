-- Screen 05: quick contractor creation and atomic task creation (#23).
grant insert (name, phone, trade) on public.contractor to authenticated;

create policy insert_own_company_contractor on public.contractor
  for insert to authenticated
  with check (
    company_id = (select private.current_company_id())
    and name ~ '[^[:space:]]'
  );

-- Only the RPC owner can insert tasks and links. Keep the caller's JWT and
-- apply the same read policies as authenticated users without inheriting
-- their other permissions. Roles can survive a local database reset.
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'gradim_task_creator') then
    create role gradim_task_creator nologin noinherit nobypassrls;
  end if;
end
$$;

grant gradim_task_creator to postgres;
grant usage on schema public, private to gradim_task_creator;
grant execute on function private.can_access_project(uuid),
  private.current_company_id() to gradim_task_creator;

grant select on public.project_phase, public.floor, public.apartment,
  public.contractor, public.task to gradim_task_creator;
alter policy read_accessible_project on public.project_phase to authenticated, gradim_task_creator;
alter policy read_accessible_project on public.floor to authenticated, gradim_task_creator;
alter policy read_accessible_project on public.apartment to authenticated, gradim_task_creator;
alter policy read_accessible_project on public.task to authenticated, gradim_task_creator;
alter policy read_own_company on public.contractor to authenticated, gradim_task_creator;

-- SELECT FOR SHARE requires UPDATE privileges. Allow locking an accessible
-- phase during creation, but reject any updated row from the RPC role.
grant update (is_active) on public.project_phase to gradim_task_creator;
create policy lock_task_phase on public.project_phase
  for update to gradim_task_creator
  using (private.can_access_project(project_id))
  with check (false);

grant insert (project_phase_id, activity, scope, floor_id, room_type_id,
  contractor_id, agreed_price, due_date) on public.task to gradim_task_creator;
grant insert (task_id, apartment_id) on public.task_apartment to gradim_task_creator;

create policy insert_accessible_task on public.task
  for insert to gradim_task_creator
  with check (
    exists (
      select 1 from public.project_phase pp
      where pp.id = task.project_phase_id and pp.is_active
        and private.can_access_project(pp.project_id)
    )
  );

create policy insert_accessible_task_apartment on public.task_apartment
  for insert to gradim_task_creator
  with check (
    exists (
      select 1 from public.task t
      join public.project_phase pp on pp.id = t.project_phase_id
      join public.floor f on f.project_id = pp.project_id
      join public.apartment a on a.floor_id = f.id
      where t.id = task_apartment.task_id and t.scope = 'apartments'
        and a.id = task_apartment.apartment_id
        and private.can_access_project(pp.project_id)
    )
  );

create function public.create_task(
  p_project_phase_id uuid,
  p_activity text,
  p_scope text,
  p_floor_id uuid default null,
  p_apartment_ids uuid[] default '{}',
  p_room_type_id uuid default null,
  p_contractor_id uuid default null,
  p_agreed_price numeric default null,
  p_due_date date default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_project uuid;
  new_task_id uuid;
  apartment_count integer := coalesce(cardinality(p_apartment_ids), 0);
  linked_count integer;
begin
  select pp.project_id into target_project
  from public.project_phase pp
  where pp.id = p_project_phase_id and pp.is_active
    and private.can_access_project(pp.project_id)
  for share;

  if not found then
    raise exception 'An active, accessible project phase is required' using errcode = '42501';
  end if;

  if p_activity is null or p_activity !~ '[^[:space:]]' then
    raise exception 'Activity is required' using errcode = '22023';
  end if;

  if p_scope is null or p_scope not in ('building', 'floor', 'apartments')
     or (p_scope = 'floor') <> (p_floor_id is not null)
     or (p_scope = 'apartments') <> (apartment_count > 0) then
    raise exception 'Invalid task scope or location' using errcode = '22023';
  end if;

  if p_floor_id is not null and not exists (
    select 1 from public.floor where id = p_floor_id and project_id = target_project
  ) then
    raise exception 'Floor must belong to the project' using errcode = '22023';
  end if;

  if p_contractor_id is not null and not exists (
    select 1 from public.contractor
    where id = p_contractor_id and company_id = private.current_company_id()
  ) then
    raise exception 'Contractor must belong to your company' using errcode = '42501';
  end if;

  if p_agreed_price < 0 or p_agreed_price = 'NaN'::numeric then
    raise exception 'Invalid agreed price' using errcode = '22023';
  end if;

  insert into public.task (project_phase_id, activity, scope, floor_id,
    room_type_id, contractor_id, agreed_price, due_date)
  values (p_project_phase_id, btrim(p_activity), p_scope, p_floor_id,
    p_room_type_id, p_contractor_id, p_agreed_price, p_due_date)
  returning id into new_task_id;

  if apartment_count > 0 then
    insert into public.task_apartment (task_id, apartment_id)
    select new_task_id, a.id
    from public.apartment a
    join public.floor f on f.id = a.floor_id
    where f.project_id = target_project and a.id = any(p_apartment_ids);

    -- An exception rolls back both the task and any links already inserted.
    get diagnostics linked_count = row_count;
    if linked_count <> apartment_count then
      raise exception 'Select distinct apartments from this project' using errcode = '22023';
    end if;
  end if;

  return new_task_id;
end
$$;

revoke all on function public.create_task(uuid, text, text, uuid, uuid[], uuid, uuid, numeric, date)
  from public, anon, service_role;
grant execute on function public.create_task(uuid, text, text, uuid, uuid[], uuid, uuid, numeric, date)
  to authenticated;

-- The new owner needs CREATE only for the ownership transfer.
grant create on schema public to gradim_task_creator;
alter function public.create_task(uuid, text, text, uuid, uuid[], uuid, uuid, numeric, date)
  owner to gradim_task_creator;
revoke create on schema public from gradim_task_creator;
