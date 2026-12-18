-- Screen 13: defect details, status changes and history (#25).
-- Both functions are owned by gradim_defect_reporter, like report_defect.

grant update (status) on public.defect to gradim_defect_reporter;

create policy update_accessible_defect on public.defect
  for update to gradim_defect_reporter
  using (exists (
    select 1 from public.task t
    join public.project_phase pp on pp.id = t.project_phase_id
    where t.id = defect.task_id and private.can_access_project(pp.project_id)
  ))
  with check (exists (
    select 1 from public.task t
    join public.project_phase pp on pp.id = t.project_phase_id
    where t.id = defect.task_id and private.can_access_project(pp.project_id)
  ));

-- Moves a defect from p_from to p_to and writes it to the history.
-- The status changes only if it is still p_from, the status the user saw.
-- Otherwise someone else changed it in the meantime: error 40001, nothing
-- is saved, and the app loads the defect again.
create function public.change_defect_status(
  p_defect_id uuid,
  p_from text,
  p_to text,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.current_user_id();
begin
  if p_to is null or p_to not in ('open', 'reported', 'in_repair', 'resolved')
     or p_to is not distinct from p_from then
    raise exception 'Invalid status change' using errcode = '22023';
  end if;

  update public.defect set status = p_to
  where id = p_defect_id and status = p_from;

  if not found then
    if exists (select 1 from public.defect where id = p_defect_id) then
      raise exception 'The defect was changed by someone else' using errcode = '40001';
    end if;
    raise exception 'An accessible defect is required' using errcode = '42501';
  end if;

  insert into public.defect_event (defect_id, new_status, entry, author_id)
  values (p_defect_id, p_to,
    nullif(btrim(coalesce(p_note, '')), ''), caller);
end
$$;

-- Adds a note and/or a photo (e.g. of the repair) to the history.
-- p_entry_id is created by the app once per entry and is the id of the
-- history entry and of the photo; the app uploads the photo to
-- {project_id}/defects/{p_entry_id}.jpg first. A retry with the same id
-- after a lost response saves nothing twice.
create function public.add_defect_entry(
  p_defect_id uuid,
  p_entry_id uuid,
  p_note text default null,
  p_with_photo boolean default false
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.current_user_id();
  target_project uuid;
  note text := nullif(btrim(coalesce(p_note, '')), '');
begin
  if p_entry_id is null then
    raise exception 'An entry id is required' using errcode = '22023';
  end if;

  select pp.project_id into target_project
  from public.defect d
  join public.task t on t.id = d.task_id
  join public.project_phase pp on pp.id = t.project_phase_id
  where d.id = p_defect_id;

  if not found then
    raise exception 'An accessible defect is required' using errcode = '42501';
  end if;

  -- Already saved by this user: a retry after a lost response.
  if exists (select 1 from public.defect_event
             where id = p_entry_id and defect_id = p_defect_id
               and author_id = caller) then
    return;
  end if;

  if note is null and not coalesce(p_with_photo, false) then
    raise exception 'A note or a photo is required' using errcode = '22023';
  end if;

  -- An id that is used already (by another entry) fails with 23505.
  insert into public.defect_event (id, defect_id, new_status, entry, author_id)
  values (p_entry_id, p_defect_id, null,
    coalesce(note, 'Photo added.'), caller);

  if coalesce(p_with_photo, false) then
    insert into public.photo (id, defect_id, author_id, storage_path)
    values (p_entry_id, p_defect_id, caller,
      target_project::text || '/defects/' || p_entry_id::text || '.jpg');
  end if;
end
$$;

grant insert (id) on public.defect_event to gradim_defect_reporter;
grant select on public.defect_event to gradim_defect_reporter;
alter policy read_accessible_project on public.defect_event
  to authenticated, gradim_defect_reporter;

revoke all on function public.change_defect_status(uuid, text, text, text)
  from public, anon, service_role;
revoke all on function public.add_defect_entry(uuid, uuid, text, boolean)
  from public, anon, service_role;
grant execute on function public.change_defect_status(uuid, text, text, text),
  public.add_defect_entry(uuid, uuid, text, boolean) to authenticated;

-- The new owner needs CREATE only for the ownership transfer.
grant create on schema public to gradim_defect_reporter;
alter function public.change_defect_status(uuid, text, text, text)
  owner to gradim_defect_reporter;
alter function public.add_defect_entry(uuid, uuid, text, boolean)
  owner to gradim_defect_reporter;
revoke create on schema public from gradim_defect_reporter;
