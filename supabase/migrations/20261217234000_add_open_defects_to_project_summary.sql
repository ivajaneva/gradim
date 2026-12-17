-- Project overview: open defects of a project (#21).
-- Same view as in #9 with one more column at the end.
create or replace view public.project_summary
with (security_invoker = true) as
select
  p.id as project_id,
  p.name,
  p.type,
  p.address,
  p.image_path,
  tasks.total_tasks,
  tasks.completed_tasks,
  tasks.in_progress_tasks,
  tasks.not_started_tasks,
  tasks.overdue_tasks,
  tasks.days_late,
  (select count(*)
     from public.project_member pm
     join public.profile pr on pr.id = pm.profile_id
     where pm.project_id = p.id and pr.role = 'engineer') as engineer_count,
  array(
    select ph.name
    from public.project_phase pp
    join public.phase ph on ph.id = pp.phase_id
    where pp.project_id = p.id and pp.is_active
      and exists (select 1 from public.task t
                  where t.project_phase_id = pp.id and t.status = 'in_progress')
    order by pp.sort_order
  ) as phases_in_progress,
  (select count(*) from public.floor f
     where f.project_id = p.id) as floor_count,
  (select count(*)
     from public.apartment a
     join public.floor f on f.id = a.floor_id
     where f.project_id = p.id) as apartment_count,
  (select count(*)
     from public.defect d
     join public.task t on t.id = d.task_id
     join public.project_phase pp on pp.id = t.project_phase_id
     where pp.project_id = p.id and d.status <> 'resolved') as open_defects
from public.project p
cross join lateral (
  select
    count(*) as total_tasks,
    count(*) filter (where t.status = 'completed') as completed_tasks,
    count(*) filter (where t.status = 'in_progress') as in_progress_tasks,
    count(*) filter (where t.status = 'not_started') as not_started_tasks,
    count(*) filter (
      where t.due_date < current_date and t.status <> 'completed') as overdue_tasks,
    coalesce(max(current_date - t.due_date) filter (
      where t.due_date < current_date and t.status <> 'completed'), 0) as days_late
  from public.task t
  join public.project_phase pp on pp.id = t.project_phase_id
  where pp.project_id = p.id and pp.is_active
) tasks;