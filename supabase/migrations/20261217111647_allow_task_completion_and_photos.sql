-- Task details and completion (#24). Historical completion times are unknown.
alter table public.task
  add column completed_at timestamptz,
  add column completion_note text;

create function private.set_task_completion()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status = 'completed' then
    if tg_op = 'INSERT' then
      -- Privileged seed inserts can supply historical examples.
      new.completed_at := coalesce(new.completed_at, now());
    elsif old.status <> 'completed' then
      new.completed_at := now();
    else
      new.completed_at := old.completed_at;
    end if;
    new.completion_note := nullif(regexp_replace(new.completion_note,
      '^[[:space:]]+|[[:space:]]+$', '', 'g'), '');
  else
    new.completed_at := null;
    new.completion_note := null;
  end if;
  return new;
end;
$$;

revoke execute on function private.set_task_completion() from public, anon, authenticated;

create trigger set_task_completion
  before insert or update on public.task
  for each row execute function private.set_task_completion();

grant update (status, completion_note) on public.task to authenticated;

-- Phase activation controls visibility in the plan, not project access.
create policy update_accessible_task on public.task
  for update to authenticated
  using (exists (
    select 1 from public.project_phase pp
    where pp.id = task.project_phase_id and private.can_access_project(pp.project_id)
  ))
  with check (exists (
    select 1 from public.project_phase pp
    where pp.id = task.project_phase_id and private.can_access_project(pp.project_id)
  ));

alter table public.photo alter column author_id set default auth.uid();
grant insert (id, task_id, storage_path) on public.photo to authenticated;

create policy insert_accessible_task_photo on public.photo
  for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and defect_id is null
    and exists (
      select 1 from public.task t
      join public.project_phase pp on pp.id = t.project_phase_id
      where t.id = photo.task_id
        and private.can_access_project(pp.project_id)
        and photo.storage_path = pp.project_id::text || '/tasks/' || photo.id::text || '.jpg'
    )
  );
