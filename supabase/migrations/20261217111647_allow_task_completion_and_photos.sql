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

-- Append detail fields and retain the existing view grants.
create or replace view public.task_overview
with (security_invoker = true) as
select
  t.id as task_id,
  pp.project_id,
  t.project_phase_id,
  p.name as phase_name,
  t.scope,
  f.id as floor_id,
  f.label as floor_label,
  r.id as room_type_id,
  r.name as room_type_name,
  c.id as contractor_id,
  c.name as contractor_name,
  c.trade as contractor_trade,
  c.phone as contractor_phone,
  t.activity,
  t.status,
  t.due_date,
  t.agreed_price,
  concat_ws(' – ',
    nullif(concat_ws(' · ',
      case t.scope
        when 'apartments' then
          case apartments.n
            when 0 then 'Apartments not specified'
            when 1 then 'Apartment ' || apartments.labels[1]
            when 2 then 'Apartments ' || array_to_string(apartments.labels, ', ')
            else apartments.n || ' apartments'
          end
        when 'floor' then f.label
        when 'building' then 'Entire building'
      end,
      case when t.scope <> 'apartments' or apartments.n > 0 then r.name end
    ), ''),
    t.activity
  ) as title,
  (t.due_date is not null and t.due_date < current_date
    and t.status <> 'completed') as is_overdue,
  apartments.labels as apartment_labels,
  t.created_at,
  t.completed_at,
  t.completion_note
from public.task t
join public.project_phase pp on pp.id = t.project_phase_id
-- A non-default phase name may be hidden by the phase read policy.
left join public.phase p on p.id = pp.phase_id
left join public.floor f on f.id = t.floor_id and f.project_id = pp.project_id
left join public.room_type r on r.id = t.room_type_id
left join public.contractor c on c.id = t.contractor_id
-- Aggregate only explicit links, never expand floor or building tasks.
cross join lateral (
  select count(*) as n,
    coalesce(array_agg(a.label order by af.sort_order,
      case when a.label ~ '^[0-9]+$' then a.label::numeric end,
      a.label, a.id), '{}'::text[]) as labels
  from public.task_apartment ta
  join public.apartment a on a.id = ta.apartment_id
  join public.floor af on af.id = a.floor_id and af.project_id = pp.project_id
  where ta.task_id = t.id and t.scope = 'apartments'
) apartments;
