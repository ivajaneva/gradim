-- Role-based read access (#19).
-- Replaces the temporary "every signed-in user reads everything" rules:
-- an engineer reads only the projects they are a member of, a director reads
-- every project of their company. Write rules are added by the feature issues
-- that need them, together with an explicit grant.

-- ---------------------------------------------------------------------------
-- Helper functions
-- They run as the owner (security definer), so policies and Storage rules can
-- use them without depending on the read rules of the tables they look at.
-- ---------------------------------------------------------------------------

-- Company of the signed-in user; null without a profile.
create function private.current_company_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select viewer.company_id
  from public.profile as viewer
  where viewer.id = (select auth.uid());
$$;

-- True when the signed-in user is a director.
create function private.is_director()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profile as viewer
    where viewer.id = (select auth.uid()) and viewer.role = 'director'
  );
$$;

-- True for a director of the project's company and for a member of the project
-- from the same company. A membership in another company's project grants nothing.
create function private.can_access_project(target_project_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.project as project
    join public.profile as viewer
      on viewer.id = (select auth.uid())
     and viewer.company_id = project.company_id
    where project.id = target_project_id
      and (
        viewer.role = 'director'
        or exists (
          select 1
          from public.project_member as member
          where member.project_id = project.id and member.profile_id = viewer.id
        )
      )
  );
$$;

revoke execute on function private.current_company_id() from public;
revoke execute on function private.is_director() from public;
revoke execute on function private.can_access_project(uuid) from public;
grant execute on function private.current_company_id() to authenticated;
grant execute on function private.is_director() to authenticated;
grant execute on function private.can_access_project(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Contractors belong to a company
-- ---------------------------------------------------------------------------
alter table public.contractor
  add column company_id uuid not null
    default private.current_company_id()
    references public.company (id);

create index on public.contractor (company_id);

-- ---------------------------------------------------------------------------
-- Privileges: signed-in users only read. Each feature issue grants the writes
-- it needs (for example `grant update (is_active) on public.project_phase`).
-- ---------------------------------------------------------------------------
revoke all on all tables in schema public from authenticated;
grant select on all tables in schema public to authenticated;

-- ---------------------------------------------------------------------------
-- Read policies
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
begin
  for t in
    select tablename
    from pg_policies
    where schemaname = 'public' and policyname = 'temp_read_authenticated'
  loop
    execute format('drop policy temp_read_authenticated on public.%I', t);
  end loop;
end
$$;

-- Company, users and contractors: own company only
create policy read_own_company on public.company
  for select to authenticated
  using (id = (select private.current_company_id()));

create policy read_own_company on public.profile
  for select to authenticated
  using (company_id = (select private.current_company_id()));

create policy read_own_company on public.contractor
  for select to authenticated
  using (company_id = (select private.current_company_id()));

-- Projects and everything linked to them
create policy read_accessible_project on public.project
  for select to authenticated
  using (private.can_access_project(id));

create policy read_accessible_project on public.project_member
  for select to authenticated
  using (private.can_access_project(project_id));

create policy read_accessible_project on public.project_phase
  for select to authenticated
  using (private.can_access_project(project_id));

create policy read_accessible_project on public.floor
  for select to authenticated
  using (private.can_access_project(project_id));

create policy read_accessible_project on public.apartment
  for select to authenticated
  using (
    exists (
      select 1
      from public.floor
      where floor.id = apartment.floor_id
        and private.can_access_project(floor.project_id)
    )
  );

create policy read_accessible_project on public.task
  for select to authenticated
  using (
    exists (
      select 1
      from public.project_phase
      where project_phase.id = task.project_phase_id
        and private.can_access_project(project_phase.project_id)
    )
  );

create policy read_accessible_project on public.task_apartment
  for select to authenticated
  using (
    exists (
      select 1
      from public.task
      join public.project_phase on project_phase.id = task.project_phase_id
      where task.id = task_apartment.task_id
        and private.can_access_project(project_phase.project_id)
    )
  );

create policy read_accessible_project on public.defect
  for select to authenticated
  using (
    exists (
      select 1
      from public.task
      join public.project_phase on project_phase.id = task.project_phase_id
      where task.id = defect.task_id
        and private.can_access_project(project_phase.project_id)
    )
  );

create policy read_accessible_project on public.defect_event
  for select to authenticated
  using (
    exists (
      select 1
      from public.defect
      join public.task on task.id = defect.task_id
      join public.project_phase on project_phase.id = task.project_phase_id
      where defect.id = defect_event.defect_id
        and private.can_access_project(project_phase.project_id)
    )
  );

-- A photo may point to a task, a defect or both; each link must be accessible.
create policy read_accessible_project on public.photo
  for select to authenticated
  using (
    (
      photo.task_id is null
      or exists (
        select 1
        from public.task
        join public.project_phase on project_phase.id = task.project_phase_id
        where task.id = photo.task_id
          and private.can_access_project(project_phase.project_id)
      )
    )
    and (
      photo.defect_id is null
      or exists (
        select 1
        from public.defect
        join public.task on task.id = defect.task_id
        join public.project_phase on project_phase.id = task.project_phase_id
        where defect.id = photo.defect_id
          and private.can_access_project(project_phase.project_id)
      )
    )
  );

-- Shared reference data
create policy read_default_phase on public.phase
  for select to authenticated
  using (is_default);

create policy read_room_type on public.room_type
  for select to authenticated
  using (true);

-- appointment, material, material_movement and material_request have no
-- policy yet, so nobody reads them from the app. Their issues add the rules.

-- ---------------------------------------------------------------------------
-- Storage: same access check as the tables, without reading them as the user
-- ---------------------------------------------------------------------------
create or replace function private.can_access_photo_object(object_name text, write_access boolean)
returns boolean
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  uuid_pattern constant text := '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}';
  path_parts text[];
begin
  -- Reject anonymous requests and requests for signed upload URLs.
  if auth.uid() is null or storage.allow_only_operation('object.sign_upload_url') then
    return false;
  end if;

  path_parts := regexp_match(object_name,
    '^(' || uuid_pattern || ')/(cover[.]jpg|(?:tasks|defects)/' || uuid_pattern || '[.]jpg)$'
  );
  if path_parts is null then
    return false;
  end if;

  -- Only a director changes the cover photo.
  return private.can_access_project(path_parts[1]::uuid)
    and (not write_access or path_parts[2] <> 'cover.jpg' or private.is_director());
end;
$$;
