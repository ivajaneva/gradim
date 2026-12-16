-- Engineers and directors can toggle phases of accessible projects (#22).
grant update (is_active) on public.project_phase to authenticated;

create policy update_accessible_project_phase on public.project_phase
  for update to authenticated
  using (private.can_access_project(project_id))
  with check (private.can_access_project(project_id));
