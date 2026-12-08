-- Room types and default construction phases are shared reference data
-- with nothing sensitive in them. The app reads them before sign-in (#5).

grant select on public.room_type, public.phase to anon;

create policy anon_read_room_type on public.room_type
  for select
  to anon
  using (true);

create policy anon_read_default_phase on public.phase
  for select
  to anon
  using (is_default);