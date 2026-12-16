-- Default construction phases (#10).
-- List from the client's site engineer for a residential building. Plumbing and
-- electrical work are split into first fix (pipes and cables inside the walls)
-- and second fix (fixtures after tiling), as the engineer placed them.
-- Sub-steps (rebar, concrete, masonry, air conditioning, lift ...) are tasks.
-- The fixed ids (30000000-...-000000000001 to ...022) are used by the tests.

insert into public.phase (id, name, sort_order, is_default)
select
  ('30000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, name, n::integer, true
from unnest(array[
  'Site survey and setting out',
  'Excavation',
  'Structural shell',
  'Roofing',
  'Exterior windows and doors',
  'Plumbing (first fix)',
  'Electrical (first fix)',
  'Plastering',
  'Facade',
  'Drywall',
  'Skim coating',
  'Floor screed',
  'Painting',
  'Tiling',
  'Plumbing (second fix)',
  'Electrical (second fix)',
  'Railings',
  'Flooring',
  'Interior doors',
  'Landscaping',
  'Installation testing',
  'Technical inspection and occupancy permit'
]) with ordinality as p (name, n);

-- Copies all default phases to a new project, in the same order.
-- security definer: signed-in users have no insert right on project_phase,
-- but the copy must also work when a director creates a project (#12).
create function private.copy_default_phases()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.project_phase (project_id, phase_id, sort_order)
  select new.id, phase.id, phase.sort_order
  from public.phase
  where phase.is_default;
  return new;
end;
$$;

revoke execute on function private.copy_default_phases() from public;

create trigger copy_default_phases
  after insert on public.project
  for each row
  execute function private.copy_default_phases();
