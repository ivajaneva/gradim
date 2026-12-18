-- Screens 10 and 12: report a defect with a photo, list the defects (#25).

alter table public.defect add column due_date date;

-- Who wrote a history entry (screen 13). Empty for older entries.
alter table public.defect_event
  add column author_id uuid references public.profile (id) on delete set null;
create index on public.defect_event (author_id);

-- ---------------------------------------------------------------------------
-- Defect code: GR-001, GR-002 ... (GR-1000 after GR-999)
-- ---------------------------------------------------------------------------
create sequence private.defect_code_seq;

-- Continue after the codes that already exist, e.g. from the seed.
select setval('private.defect_code_seq', max(substring(code from 4)::bigint))
from public.defect
where code ~ '^GR-[0-9]+$'
having count(*) > 0;

create function private.next_defect_code()
returns text
language sql
volatile
security definer
set search_path = ''
as $$
  select 'GR-' || lpad(n::text, greatest(3, length(n::text)), '0')
  from (select nextval('private.defect_code_seq') as n) as next;
$$;

revoke execute on function private.next_defect_code() from public, anon, authenticated;

alter table public.defect alter column code set default private.next_defect_code();

-- ---------------------------------------------------------------------------
-- Writing: only through report_defect, owned by its own role
-- ---------------------------------------------------------------------------
-- The same pattern as create_task (#23): the RPC role keeps the caller's JWT
-- and has the same read policies as authenticated users, so the database
-- checks every row the function writes. Clients cannot insert directly.
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'gradim_defect_reporter') then
    create role gradim_defect_reporter nologin noinherit nobypassrls;
  end if;
end
$$;

grant gradim_defect_reporter to postgres;

-- The RPC role has no access to the auth schema; it reads the caller's id here.
create function private.current_user_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid();
$$;

revoke execute on function private.current_user_id() from public, anon, authenticated;

grant usage on schema public, private to gradim_defect_reporter;
grant execute on function private.can_access_project(uuid),
  private.next_defect_code(), private.current_user_id() to gradim_defect_reporter;

grant select on public.task, public.project_phase, public.floor, public.apartment,
  public.task_apartment, public.task_by_apartment, public.defect
  to gradim_defect_reporter;
alter policy read_accessible_project on public.task
  to authenticated, gradim_task_creator, gradim_defect_reporter;
alter policy read_accessible_project on public.project_phase
  to authenticated, gradim_task_creator, gradim_defect_reporter;
alter policy read_accessible_project on public.floor
  to authenticated, gradim_task_creator, gradim_defect_reporter;
alter policy read_accessible_project on public.apartment
  to authenticated, gradim_task_creator, gradim_defect_reporter;
alter policy read_accessible_project on public.task_apartment
  to authenticated, gradim_defect_reporter;
alter policy read_accessible_project on public.defect
  to authenticated, gradim_defect_reporter;

grant insert (id, task_id, apartment_id, room_type_id, contractor_id,
  reported_by, severity, note, due_date) on public.defect to gradim_defect_reporter;
grant insert (defect_id, new_status, entry, author_id) on public.defect_event to gradim_defect_reporter;
grant insert (id, defect_id, author_id, storage_path) on public.photo to gradim_defect_reporter;

create policy insert_accessible_defect on public.defect
  for insert to gradim_defect_reporter
  with check (
    reported_by = (select private.current_user_id())
    and exists (
      select 1 from public.task t
      join public.project_phase pp on pp.id = t.project_phase_id
      where t.id = defect.task_id and private.can_access_project(pp.project_id)
    )
  );

create policy insert_accessible_defect_event on public.defect_event
  for insert to gradim_defect_reporter
  with check (
    author_id = (select private.current_user_id())
    and exists (select 1 from public.defect d where d.id = defect_event.defect_id)
  );

create policy insert_accessible_defect_photo on public.photo
  for insert to gradim_defect_reporter
  with check (
    task_id is null
    and author_id = (select private.current_user_id())
    and exists (
      select 1 from public.defect d
      join public.task t on t.id = d.task_id
      join public.project_phase pp on pp.id = t.project_phase_id
      where d.id = photo.defect_id
        and photo.storage_path = pp.project_id::text || '/defects/' || photo.id::text || '.jpg'
    )
  );

-- Saves the defect, its first history entry ('open') and the photo in one
-- transaction. The contractor and the room type come from the task.
-- The app uploads the photo to {project_id}/defects/{p_photo_id}.jpg first.
-- p_defect_id comes from the app, so a retry after a lost response does not
-- save the same defect twice.
create function public.report_defect(
  p_defect_id uuid,
  p_task_id uuid,
  p_note text,
  p_severity text default 'medium',
  p_apartment_id uuid default null,
  p_due_date date default null,
  p_photo_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_project uuid;
  task_room uuid;
  task_contractor uuid;
  existing_reporter uuid;
  caller uuid := private.current_user_id();
begin
  if p_defect_id is null then
    raise exception 'A defect id is required' using errcode = '22023';
  end if;

  -- A retry of a defect that was already saved.
  select reported_by into existing_reporter from public.defect where id = p_defect_id;
  if found then
    if existing_reporter is distinct from caller then
      raise exception 'Defect id already used' using errcode = '23505';
    end if;
    return p_defect_id;
  end if;

  select pp.project_id, t.room_type_id, t.contractor_id
    into target_project, task_room, task_contractor
  from public.task t
  join public.project_phase pp on pp.id = t.project_phase_id
  where t.id = p_task_id and private.can_access_project(pp.project_id);

  if not found then
    raise exception 'An accessible task is required' using errcode = '42501';
  end if;

  if p_note is null or p_note !~ '[^[:space:]]' then
    raise exception 'A description is required' using errcode = '22023';
  end if;

  if p_severity is null or p_severity not in ('low', 'medium', 'high', 'critical') then
    raise exception 'Invalid severity' using errcode = '22023';
  end if;

  if p_due_date < current_date then
    raise exception 'The due date cannot be in the past' using errcode = '22023';
  end if;

  if p_apartment_id is not null and not exists (
    select 1 from public.task_by_apartment
    where task_id = p_task_id and apartment_id = p_apartment_id
  ) then
    raise exception 'The apartment is not covered by the task' using errcode = '22023';
  end if;

  insert into public.defect (id, task_id, apartment_id, room_type_id,
    contractor_id, reported_by, severity, note, due_date)
  values (p_defect_id, p_task_id, p_apartment_id, task_room,
    task_contractor, caller, p_severity, btrim(p_note), p_due_date);

  insert into public.defect_event (defect_id, new_status, entry, author_id)
  values (p_defect_id, 'open', 'Defect reported.', caller);

  if p_photo_id is not null then
    insert into public.photo (id, defect_id, author_id, storage_path)
    values (p_photo_id, p_defect_id, caller,
      target_project::text || '/defects/' || p_photo_id::text || '.jpg');
  end if;

  return p_defect_id;
end
$$;

revoke all on function public.report_defect(uuid, uuid, text, text, uuid, date, uuid)
  from public, anon, service_role;
grant execute on function public.report_defect(uuid, uuid, text, text, uuid, date, uuid)
  to authenticated;

-- The new owner needs CREATE only for the ownership transfer.
grant create on schema public to gradim_defect_reporter;
alter function public.report_defect(uuid, uuid, text, text, uuid, date, uuid)
  owner to gradim_defect_reporter;
revoke create on schema public from gradim_defect_reporter;

-- ---------------------------------------------------------------------------
-- Defect list (screen 12)
-- ---------------------------------------------------------------------------
create view public.defect_overview
with (security_invoker = true) as
select
  d.id as defect_id,
  d.code,
  pp.project_id,
  pr.name as project_name,
  d.task_id,
  t.activity as task_activity,
  a.label as apartment_label,
  r.name as room_type_name,
  c.name as contractor_name,
  c.phone as contractor_phone,
  c.trade as contractor_trade,
  d.severity,
  d.status,
  d.note,
  d.due_date,
  (d.due_date is not null and d.due_date < current_date
    and d.status <> 'resolved') as is_overdue,
  d.created_at,
  (select ph.storage_path from public.photo ph
   where ph.defect_id = d.id
   order by ph.created_at, ph.id
   limit 1) as photo_path
from public.defect d
join public.task t on t.id = d.task_id
join public.project_phase pp on pp.id = t.project_phase_id
join public.project pr on pr.id = pp.project_id
left join public.apartment a on a.id = d.apartment_id
left join public.room_type r on r.id = d.room_type_id
left join public.contractor c on c.id = d.contractor_id;

revoke all on public.defect_overview from public, anon, authenticated;
grant select on public.defect_overview to authenticated;
