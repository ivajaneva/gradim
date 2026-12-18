-- Gradim: LOCAL test data only. Runs on `supabase db reset` and on the first
-- `supabase start`. The accounts and password are listed in
-- dokumentacija/razvoj-lokalno.md. Never run this against a real server.

-- ---------------------------------------------------------------------------
-- Company
-- ---------------------------------------------------------------------------
insert into public.company (id, name) values
  ('10000000-0000-0000-0000-000000000001', 'Aleks Stanovi');

-- ---------------------------------------------------------------------------
-- Users: 1 director, 2 engineers. Shared password: Gradim123!
-- GoTrue cannot read NULL in the token columns, hence the empty strings.
-- ---------------------------------------------------------------------------
create temporary table seed_user (
  id        uuid,
  email     text,
  full_name text,
  phone     text,
  role      text
);

insert into seed_user values
  ('20000000-0000-0000-0000-000000000001', 'director@gradim.test',  'Marko Jović',    '+381 60 000 0001', 'director'),
  ('20000000-0000-0000-0000-000000000002', 'engineer1@gradim.test', 'Ana Stanković',  '+381 60 000 0002', 'engineer'),
  ('20000000-0000-0000-0000-000000000003', 'engineer2@gradim.test', 'Nikola Perić',   '+381 60 000 0003', 'engineer');

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
)
select
  '00000000-0000-0000-0000-000000000000', id, 'authenticated', 'authenticated', email,
  extensions.crypt('Gradim123!', extensions.gen_salt('bf')), now(),
  '{"provider": "email", "providers": ["email"]}', '{}', now(), now(),
  '', '', '', ''
from seed_user;

insert into auth.identities (
  user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at
)
select
  id, id::text, 'email',
  jsonb_build_object('sub', id::text, 'email', email, 'email_verified', true),
  now(), now(), now()
from seed_user;

insert into public.profile (id, company_id, full_name, phone, role)
select id, '10000000-0000-0000-0000-000000000001', full_name, phone, role
from seed_user;

drop table seed_user;

-- ---------------------------------------------------------------------------
-- Room types
-- ---------------------------------------------------------------------------
insert into public.room_type (name, is_common) values
  ('Bathroom', false),
  ('Toilet', false),
  ('Kitchen', false),
  ('Living room', false),
  ('Bedroom', false),
  ('Children''s room', false),
  ('Hallway', false),
  ('Balcony', false),
  ('Stairwell', true),
  ('Facade', true),
  ('Roof', true),
  ('Basement', true),
  ('Garage', true),
  ('Yard', true);

-- ---------------------------------------------------------------------------
-- Existing projects with cover photos. Dates are relative to the reset day,
-- so Liman 4 stays late and Zlatibor stays on schedule (#20).
-- ---------------------------------------------------------------------------
insert into public.project (
  id, company_id, name, type, address, start_date, deadline, budget, material_budget, image_path
) values
  ('40000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001',
   'Liman 4 Residential Building', 'residential_building',
   'Bulevar despota Stefana 12, Novi Sad', current_date - 300, current_date + 150, 120000000, 45000000,
   '40000000-0000-0000-0000-000000000001/cover.jpg'),
  ('40000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001',
   'Zlatibor Family House', 'house',
   'Zlatibor, Čajetina', current_date - 90, current_date + 200, 18000000, 7000000,
   '40000000-0000-0000-0000-000000000002/cover.jpg');

insert into public.project_member (project_id, profile_id, is_lead) values
  ('40000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', true),
  ('40000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000003', true);

-- ---------------------------------------------------------------------------
-- Floors and apartments
-- ---------------------------------------------------------------------------
insert into public.floor (id, project_id, label, sort_order) values
  ('50000000-0000-0000-0000-000000000010', '40000000-0000-0000-0000-000000000001', 'Ground floor', 0),
  ('50000000-0000-0000-0000-000000000011', '40000000-0000-0000-0000-000000000001', '1st floor', 1),
  ('50000000-0000-0000-0000-000000000012', '40000000-0000-0000-0000-000000000001', '2nd floor', 2),
  ('50000000-0000-0000-0000-000000000013', '40000000-0000-0000-0000-000000000001', '3rd floor', 3),
  ('50000000-0000-0000-0000-000000000014', '40000000-0000-0000-0000-000000000001', '4th floor', 4),
  ('50000000-0000-0000-0000-000000000020', '40000000-0000-0000-0000-000000000002', 'Ground floor', 0),
  ('50000000-0000-0000-0000-000000000021', '40000000-0000-0000-0000-000000000002', '1st floor', 1);

-- Liman 4: apartments 1-24, six on each of floors 1-4
insert into public.apartment (floor_id, label)
select
  ('50000000-0000-0000-0000-00000000001' || ((n - 1) / 6 + 1))::uuid, n::text
from generate_series(1, 24) as n;

-- Zlatibor house: one apartment per floor
insert into public.apartment (floor_id, label) values
  ('50000000-0000-0000-0000-000000000020', '1'),
  ('50000000-0000-0000-0000-000000000021', '2');

-- ---------------------------------------------------------------------------
-- Contractors
-- ---------------------------------------------------------------------------
-- The seed runs without a signed-in user, so company_id is set explicitly.
-- Fixed ids 60000000-...-000000000001 to ...020 are used by the tasks below.
-- Trades follow the client's site engineer's list (#20).
insert into public.contractor (id, company_id, name, trade, phone)
select
  ('60000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid,
  '10000000-0000-0000-0000-000000000001', name, trade, phone
from (values
  (1, 'Jovan Petrović', 'Tiling', '+381 60 000 0101'),
  (2, 'Volt Ltd', 'Electrical', '+381 60 000 0102'),
  (3, 'Termo Instal', 'Plumbing and heating', '+381 60 000 0103'),
  (4, 'Plaster Team Ž.', 'Plastering and screed', '+381 60 000 0104'),
  (5, 'Kovač Carpentry', 'Carpentry', '+381 60 000 0105'),
  (6, 'Geo Mera', 'Surveying', '+381 60 000 0106'),
  (7, 'Kop Trans', 'Excavation and haulage', '+381 60 000 0107'),
  (8, 'Armatura Plus', 'Rebar', '+381 60 000 0108'),
  (9, 'Zidar Team', 'Masonry', '+381 60 000 0109'),
  (10, 'Izolacija Pro', 'Insulation', '+381 60 000 0110'),
  (11, 'Lim Krov', 'Sheet metal', '+381 60 000 0111'),
  (12, 'Stolarija Nikolić', 'Windows and doors', '+381 60 000 0112'),
  (13, 'Klima Servis', 'Heating and cooling', '+381 60 000 0113'),
  (14, 'Fasada Studio', 'Facade', '+381 60 000 0114'),
  (15, 'Gips Montaža', 'Drywall', '+381 60 000 0115'),
  (16, 'Lift Tehnik', 'Lifts', '+381 60 000 0116'),
  (17, 'Moler Majstor', 'Painting', '+381 60 000 0117'),
  (18, 'Bravar Metal', 'Metalwork', '+381 60 000 0118'),
  (19, 'Parket Pod', 'Flooring', '+381 60 000 0119'),
  (20, 'Kontrol Ing', 'Installation testing', '+381 60 000 0120')
) as c (n, name, trade, phone);

-- ---------------------------------------------------------------------------
-- Phase dates (#20)
-- Offsets are days from the reset day. Liman 4 is in phase 14 (Tiling) and
-- runs late, Zlatibor is in phase 4 (Roofing) and on schedule. Liman 4 is on a
-- city boulevard without a yard, so Landscaping (20) is switched off.
-- ---------------------------------------------------------------------------
update public.project_phase as pp
set planned_start = current_date + v.planned_start,
    planned_end = current_date + v.planned_end,
    started_on = current_date + v.started,
    ended_on = current_date + v.ended,
    is_active = v.active
from (values
  -- Liman 4
  ('40000000-0000-0000-0000-000000000001', 1, -300, -295, -300, -295, true),
  ('40000000-0000-0000-0000-000000000001', 2, -295, -280, -295, -280, true),
  ('40000000-0000-0000-0000-000000000001', 3, -280, -190, -280, -190, true),
  ('40000000-0000-0000-0000-000000000001', 4, -190, -170, -190, -170, true),
  ('40000000-0000-0000-0000-000000000001', 5, -170, -155, -170, -155, true),
  ('40000000-0000-0000-0000-000000000001', 6, -155, -140, -155, -140, true),
  ('40000000-0000-0000-0000-000000000001', 7, -140, -125, -140, -125, true),
  ('40000000-0000-0000-0000-000000000001', 8, -125, -100, -125, -100, true),
  ('40000000-0000-0000-0000-000000000001', 9, -100, -75, -100, -75, true),
  ('40000000-0000-0000-0000-000000000001', 10, -75, -55, -75, -55, true),
  ('40000000-0000-0000-0000-000000000001', 11, -55, -45, -55, -45, true),
  ('40000000-0000-0000-0000-000000000001', 12, -45, -35, -45, -35, true),
  ('40000000-0000-0000-0000-000000000001', 13, -35, -20, -35, -20, true),
  ('40000000-0000-0000-0000-000000000001', 14, -20, 5, -20, null, true),
  ('40000000-0000-0000-0000-000000000001', 15, 5, 20, null, null, true),
  ('40000000-0000-0000-0000-000000000001', 16, 20, 35, null, null, true),
  ('40000000-0000-0000-0000-000000000001', 17, 35, 50, null, null, true),
  ('40000000-0000-0000-0000-000000000001', 18, 50, 75, null, null, true),
  ('40000000-0000-0000-0000-000000000001', 19, 75, 95, null, null, true),
  ('40000000-0000-0000-0000-000000000001', 20, null, null, null, null, false),
  ('40000000-0000-0000-0000-000000000001', 21, 95, 110, null, null, true),
  ('40000000-0000-0000-0000-000000000001', 22, 110, 140, null, null, true),
  -- Zlatibor
  ('40000000-0000-0000-0000-000000000002', 1, -90, -88, -90, -88, true),
  ('40000000-0000-0000-0000-000000000002', 2, -88, -80, -88, -80, true),
  ('40000000-0000-0000-0000-000000000002', 3, -80, -25, -80, -25, true),
  ('40000000-0000-0000-0000-000000000002', 4, -25, 10, -25, null, true),
  ('40000000-0000-0000-0000-000000000002', 5, 10, 20, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 6, 20, 30, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 7, 30, 40, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 8, 40, 55, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 9, 55, 70, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 10, 70, 80, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 11, 80, 88, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 12, 88, 95, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 13, 95, 105, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 14, 105, 120, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 15, 120, 128, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 16, 128, 136, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 17, 136, 145, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 18, 145, 160, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 19, 160, 172, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 20, 172, 182, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 21, 182, 188, null, null, true),
  ('40000000-0000-0000-0000-000000000002', 22, 188, 195, null, null, true)
) as v (project_id, phase_no, planned_start, planned_end, started, ended, active)
where pp.project_id = v.project_id::uuid
  and pp.phase_id = ('30000000-0000-0000-0000-' || lpad(v.phase_no::text, 12, '0'))::uuid;

-- ---------------------------------------------------------------------------
-- Tasks (#20)
-- Fixed ids: Liman 4 70000000-...-000000000101 to ...146,
-- Zlatibor 70000000-...-000000000201 to ...210 (used by tests and defects).
-- due is in days from the reset day; floor is the floor's sort_order;
-- apartments from-to is used only for the scope 'apartments'.
-- ---------------------------------------------------------------------------
create temporary table seed_task (
  n integer, project_id uuid, phase_no integer, scope text, floor_no integer,
  room text, contractor_no integer, activity text, status text, due integer,
  price numeric, apartment_from integer, apartment_to integer
);

insert into seed_task values
  -- Liman 4: phases 1-13 completed
  (101, '40000000-0000-0000-0000-000000000001', 1, 'building', null, null, 6, 'Site survey and setting out', 'completed', -295, 350000, null, null),
  (102, '40000000-0000-0000-0000-000000000001', 2, 'building', null, null, 7, 'Excavation', 'completed', -280, 2800000, null, null),
  (103, '40000000-0000-0000-0000-000000000001', 3, 'building', null, null, 8, 'Foundation rebar', 'completed', -265, 3200000, null, null),
  (104, '40000000-0000-0000-0000-000000000001', 3, 'building', null, null, 5, 'Foundation concrete', 'completed', -255, 4100000, null, null),
  (105, '40000000-0000-0000-0000-000000000001', 3, 'building', null, null, 8, 'Floor slab rebar', 'completed', -220, 5400000, null, null),
  (106, '40000000-0000-0000-0000-000000000001', 3, 'building', null, null, 5, 'Floor slab concrete', 'completed', -200, 6900000, null, null),
  (107, '40000000-0000-0000-0000-000000000001', 3, 'floor', 0, null, 9, 'Masonry', 'completed', -230, 1100000, null, null),
  (108, '40000000-0000-0000-0000-000000000001', 3, 'floor', 1, null, 9, 'Masonry', 'completed', -220, 1300000, null, null),
  (109, '40000000-0000-0000-0000-000000000001', 3, 'floor', 2, null, 9, 'Masonry', 'completed', -210, 1300000, null, null),
  (110, '40000000-0000-0000-0000-000000000001', 3, 'floor', 3, null, 9, 'Masonry', 'completed', -200, 1300000, null, null),
  (111, '40000000-0000-0000-0000-000000000001', 3, 'floor', 4, null, 9, 'Masonry', 'completed', -190, 1300000, null, null),
  (112, '40000000-0000-0000-0000-000000000001', 4, 'building', null, 'Roof', 5, 'Roof structure', 'completed', -180, 2600000, null, null),
  (113, '40000000-0000-0000-0000-000000000001', 4, 'building', null, 'Roof', 10, 'Roof insulation', 'completed', -175, 1400000, null, null),
  (114, '40000000-0000-0000-0000-000000000001', 4, 'building', null, 'Roof', 11, 'Sheet metal work', 'completed', -170, 900000, null, null),
  (115, '40000000-0000-0000-0000-000000000001', 5, 'building', null, null, 12, 'Windows and exterior doors', 'completed', -155, 7800000, null, null),
  (116, '40000000-0000-0000-0000-000000000001', 6, 'building', null, null, 3, 'Water supply pipes', 'completed', -145, 1600000, null, null),
  (117, '40000000-0000-0000-0000-000000000001', 6, 'building', null, null, 3, 'Drainage pipes', 'completed', -142, 1400000, null, null),
  (118, '40000000-0000-0000-0000-000000000001', 6, 'building', null, null, 3, 'Ventilation', 'completed', -140, 700000, null, null),
  (119, '40000000-0000-0000-0000-000000000001', 7, 'building', null, null, 2, 'High-voltage wiring', 'completed', -130, 2200000, null, null),
  (120, '40000000-0000-0000-0000-000000000001', 7, 'building', null, null, 2, 'Low-voltage wiring', 'completed', -125, 900000, null, null),
  (121, '40000000-0000-0000-0000-000000000001', 8, 'building', null, null, 4, 'Plastering', 'completed', -100, 3800000, null, null),
  (122, '40000000-0000-0000-0000-000000000001', 8, 'building', null, null, 13, 'Heating and cooling installation', 'completed', -105, 4600000, null, null),
  (123, '40000000-0000-0000-0000-000000000001', 9, 'building', null, 'Facade', 14, 'Facade insulation', 'completed', -85, 3900000, null, null),
  (124, '40000000-0000-0000-0000-000000000001', 9, 'building', null, 'Facade', 14, 'Facade finish', 'completed', -75, 1800000, null, null),
  (125, '40000000-0000-0000-0000-000000000001', 10, 'building', null, null, 15, 'Drywall partitions', 'completed', -60, 2100000, null, null),
  (126, '40000000-0000-0000-0000-000000000001', 10, 'building', null, 'Stairwell', 16, 'Lift installation', 'completed', -55, 5200000, null, null),
  (127, '40000000-0000-0000-0000-000000000001', 11, 'building', null, null, 17, 'Skim coating', 'completed', -45, 1500000, null, null),
  (128, '40000000-0000-0000-0000-000000000001', 12, 'building', null, null, 4, 'Floor screed', 'completed', -35, 1700000, null, null),
  (129, '40000000-0000-0000-0000-000000000001', 13, 'floor', 1, null, 17, 'Painting', 'completed', -32, 450000, null, null),
  (130, '40000000-0000-0000-0000-000000000001', 13, 'floor', 2, null, 17, 'Painting', 'completed', -28, 450000, null, null),
  (131, '40000000-0000-0000-0000-000000000001', 13, 'floor', 3, null, 17, 'Painting', 'completed', -24, 450000, null, null),
  (132, '40000000-0000-0000-0000-000000000001', 13, 'floor', 4, null, 17, 'Painting', 'completed', -20, 450000, null, null),
  -- Liman 4: phase 14 in progress, two tasks are late (134, 137)
  (133, '40000000-0000-0000-0000-000000000001', 14, 'apartments', null, 'Bathroom', 1, 'Tiling', 'completed', -10, 1800000, 1, 12),
  (134, '40000000-0000-0000-0000-000000000001', 14, 'apartments', null, 'Bathroom', 1, 'Tiling', 'in_progress', -3, 1800000, 13, 24),
  (135, '40000000-0000-0000-0000-000000000001', 14, 'building', null, 'Kitchen', 1, 'Tiling', 'in_progress', 5, 1200000, null, null),
  (136, '40000000-0000-0000-0000-000000000001', 14, 'building', null, 'Balcony', 1, 'Tiling', 'not_started', 5, 800000, null, null),
  (137, '40000000-0000-0000-0000-000000000001', 14, 'building', null, 'Stairwell', 1, 'Tiling', 'not_started', -2, 600000, null, null),
  -- Liman 4: phases 15-21 not started
  (138, '40000000-0000-0000-0000-000000000001', 15, 'apartments', null, 'Bathroom', 3, 'Sanitary fixtures', 'not_started', 20, 2400000, 1, 24),
  (139, '40000000-0000-0000-0000-000000000001', 15, 'building', null, null, 3, 'Water meters', 'not_started', 18, 500000, null, null),
  (140, '40000000-0000-0000-0000-000000000001', 16, 'building', null, null, 2, 'Main electrical panels', 'not_started', 30, 900000, null, null),
  (141, '40000000-0000-0000-0000-000000000001', 16, 'apartments', null, null, 2, 'Sockets, switches and lights', 'not_started', 35, 1600000, 1, 24),
  (142, '40000000-0000-0000-0000-000000000001', 17, 'building', null, 'Balcony', 18, 'Balcony railings', 'not_started', 45, 1300000, null, null),
  (143, '40000000-0000-0000-0000-000000000001', 17, 'building', null, 'Stairwell', 18, 'Stair railings', 'not_started', 50, 700000, null, null),
  (144, '40000000-0000-0000-0000-000000000001', 18, 'apartments', null, 'Living room', 19, 'Laminate flooring', 'not_started', 70, 3100000, 1, 24),
  (145, '40000000-0000-0000-0000-000000000001', 19, 'apartments', null, null, 12, 'Interior doors', 'not_started', 90, 2600000, 1, 24),
  (146, '40000000-0000-0000-0000-000000000001', 21, 'building', null, null, 20, 'Plumbing and electrical testing', 'not_started', 108, 400000, null, null),
  -- Zlatibor: on schedule, nothing is late
  (201, '40000000-0000-0000-0000-000000000002', 1, 'building', null, null, 6, 'Site survey and setting out', 'completed', -88, 120000, null, null),
  (202, '40000000-0000-0000-0000-000000000002', 2, 'building', null, null, 7, 'Excavation', 'completed', -80, 600000, null, null),
  (203, '40000000-0000-0000-0000-000000000002', 3, 'building', null, null, 8, 'Foundation rebar', 'completed', -70, 700000, null, null),
  (204, '40000000-0000-0000-0000-000000000002', 3, 'building', null, null, 5, 'Foundation concrete', 'completed', -62, 900000, null, null),
  (205, '40000000-0000-0000-0000-000000000002', 3, 'floor', 0, null, 9, 'Masonry', 'completed', -45, 800000, null, null),
  (206, '40000000-0000-0000-0000-000000000002', 3, 'floor', 1, null, 9, 'Masonry', 'completed', -30, 800000, null, null),
  (207, '40000000-0000-0000-0000-000000000002', 4, 'building', null, 'Roof', 5, 'Roof structure', 'completed', -10, 1100000, null, null),
  (208, '40000000-0000-0000-0000-000000000002', 4, 'building', null, 'Roof', 10, 'Roof insulation', 'in_progress', 5, 600000, null, null),
  (209, '40000000-0000-0000-0000-000000000002', 4, 'building', null, 'Roof', 11, 'Sheet metal work', 'not_started', 10, 400000, null, null),
  (210, '40000000-0000-0000-0000-000000000002', 5, 'building', null, null, 12, 'Windows and exterior doors', 'not_started', 20, 1500000, null, null);

insert into public.task (
  id, project_phase_id, scope, floor_id, room_type_id, contractor_id,
  activity, status, due_date, agreed_price, created_at, completed_at, completion_note
)
select
  ('70000000-0000-0000-0000-' || lpad(t.n::text, 12, '0'))::uuid,
  pp.id, t.scope, f.id, rt.id,
  ('60000000-0000-0000-0000-' || lpad(t.contractor_no::text, 12, '0'))::uuid,
  t.activity, t.status, current_date + t.due, t.price,
  -- Illustrative history for completed work only, within the phase timeline.
  case when t.status = 'completed'
    then greatest(pp.started_on, current_date + t.due - 7) + time '08:00'
    else now() end,
  case when t.status = 'completed'
    then current_date + t.due - (t.n % 2) + time '16:00' end,
  case t.n
    when 104 then 'Foundation concrete poured and inspected.'
    when 119 then 'Wiring checked before plastering.'
    when 129 then 'Final coat inspected on the first floor.'
    when 133 then 'Bathroom tiling inspected in apartments 1–12.'
    when 207 then 'Roof structure inspected and approved.'
  end
from seed_task as t
join public.project_phase as pp
  on pp.project_id = t.project_id
 and pp.phase_id = ('30000000-0000-0000-0000-' || lpad(t.phase_no::text, 12, '0'))::uuid
left join public.floor as f
  on f.project_id = t.project_id and f.sort_order = t.floor_no
left join public.room_type as rt
  on rt.name = t.room;

insert into public.task_apartment (task_id, apartment_id)
select ('70000000-0000-0000-0000-' || lpad(t.n::text, 12, '0'))::uuid, a.id
from seed_task as t
join public.floor as f on f.project_id = t.project_id
join public.apartment as a on a.floor_id = f.id
where t.scope = 'apartments'
  and a.label::integer between t.apartment_from and t.apartment_to;

drop table seed_task;

-- ---------------------------------------------------------------------------
-- Defects (#20, for #24 and #25)
-- Fixed ids 80000000-...-000000000001 to ...008. All four statuses and all four
-- severities. created is in days before the reset.
-- ---------------------------------------------------------------------------
insert into public.defect (
  id, task_id, apartment_id, room_type_id, contractor_id, reported_by,
  code, severity, status, note, created_at
)
select
  ('80000000-0000-0000-0000-' || lpad(d.n::text, 12, '0'))::uuid,
  ('70000000-0000-0000-0000-' || lpad(d.task_no::text, 12, '0'))::uuid,
  a.id, rt.id,
  ('60000000-0000-0000-0000-' || lpad(d.contractor_no::text, 12, '0'))::uuid,
  d.reported_by::uuid, d.code, d.severity, d.status, d.note,
  now() - d.created_days_ago * interval '1 day'
from (values
  (1, 131, '40000000-0000-0000-0000-000000000001', '14', 'Living room', 17, '20000000-0000-0000-0000-000000000002', 'GR-001', 'low', 'resolved', 'Paint is peeling next to the window.', 22),
  (2, 133, '40000000-0000-0000-0000-000000000001', '5', 'Bathroom', 1, '20000000-0000-0000-0000-000000000002', 'GR-002', 'medium', 'in_repair', 'Cracked floor tile next to the door frame.', 8),
  (3, 121, '40000000-0000-0000-0000-000000000001', '9', 'Hallway', 4, '20000000-0000-0000-0000-000000000002', 'GR-003', 'medium', 'reported', 'Crack in the plaster next to the door frame.', 6),
  (4, 119, '40000000-0000-0000-0000-000000000001', '18', null, 2, '20000000-0000-0000-0000-000000000002', 'GR-004', 'high', 'open', 'Socket box is in the wrong place, too close to the floor.', 2),
  (5, 124, '40000000-0000-0000-0000-000000000001', null, 'Facade', 14, '20000000-0000-0000-0000-000000000002', 'GR-005', 'high', 'in_repair', 'Damaged facade insulation below a 3rd floor window.', 12),
  (6, 116, '40000000-0000-0000-0000-000000000001', '21', 'Bathroom', 3, '20000000-0000-0000-0000-000000000002', 'GR-006', 'critical', 'resolved', 'Leaking pipe joint behind the bathroom wall.', 120),
  (7, 133, '40000000-0000-0000-0000-000000000001', '12', 'Bathroom', 1, '20000000-0000-0000-0000-000000000002', 'GR-007', 'high', 'open', 'Grout is missing between floor tiles.', 1),
  (8, 204, '40000000-0000-0000-0000-000000000002', null, null, 5, '20000000-0000-0000-0000-000000000003', 'GR-008', 'low', 'resolved', 'Uneven concrete surface on the foundation.', 55)
) as d (n, task_no, project_id, apartment, room, contractor_no, reported_by, code, severity, status, note, created_days_ago)
left join lateral (
  select apartment.id
  from public.apartment
  join public.floor on floor.id = apartment.floor_id
  where floor.project_id = d.project_id::uuid and apartment.label = d.apartment
) as a on true
left join public.room_type as rt on rt.name = d.room;

-- Due dates for repairs that are not finished: one late, the others ahead (#25).
update public.defect set due_date = current_date + d.days
from (values
  ('80000000-0000-0000-0000-000000000002'::uuid, -3),
  ('80000000-0000-0000-0000-000000000003'::uuid, 5),
  ('80000000-0000-0000-0000-000000000004'::uuid, 7),
  ('80000000-0000-0000-0000-000000000005'::uuid, 2),
  ('80000000-0000-0000-0000-000000000007'::uuid, 10)
) as d (id, days)
where defect.id = d.id;

-- New defects continue after GR-008 (#25).
select setval('private.defect_code_seq', 8);

-- History: every status a defect went through, one step every two days.
-- The engineer who reported the defect also wrote its history (#25).
insert into public.defect_event (defect_id, new_status, entry, created_at, author_id)
select defect.id, step.status, step.entry,
  defect.created_at + (step.n - 1) * interval '2 days', defect.reported_by
from public.defect
join (values
  (1, 'open', 'Defect reported on site.'),
  (2, 'reported', 'Contractor notified.'),
  (3, 'in_repair', 'Repair started.'),
  (4, 'resolved', 'Repair checked and accepted.')
) as step (n, status, entry)
  on step.n <= case defect.status
    when 'open' then 1 when 'reported' then 2 when 'in_repair' then 3 else 4 end
where defect.id::text like '80000000-%';

-- ---------------------------------------------------------------------------
-- Photos (#20, for #24 and #25)
-- The files are in seed_images/photos/ under the same paths and are uploaded
-- to Storage on db reset. Fixed ids 90000000-...-000000000001 to ...006.
-- ---------------------------------------------------------------------------
insert into public.photo (id, task_id, defect_id, author_id, storage_path, created_at) values
  -- Tasks: tiling in progress, then finished work
  ('90000000-0000-0000-0000-000000000001', '70000000-0000-0000-0000-000000000135', null, '20000000-0000-0000-0000-000000000002',
   '40000000-0000-0000-0000-000000000001/tasks/90000000-0000-0000-0000-000000000001.jpg', now() - interval '2 days'),
  ('90000000-0000-0000-0000-000000000002', '70000000-0000-0000-0000-000000000129', null, '20000000-0000-0000-0000-000000000002',
   '40000000-0000-0000-0000-000000000001/tasks/90000000-0000-0000-0000-000000000002.jpg', now() - interval '32 days'),
  ('90000000-0000-0000-0000-000000000003', '70000000-0000-0000-0000-000000000119', null, '20000000-0000-0000-0000-000000000002',
   '40000000-0000-0000-0000-000000000001/tasks/90000000-0000-0000-0000-000000000003.jpg', now() - interval '130 days'),
  ('90000000-0000-0000-0000-000000000004', '70000000-0000-0000-0000-000000000133', null, '20000000-0000-0000-0000-000000000002',
   '40000000-0000-0000-0000-000000000001/tasks/90000000-0000-0000-0000-000000000004.jpg', now() - interval '10 days'),
  -- Defects
  ('90000000-0000-0000-0000-000000000005', null, '80000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002',
   '40000000-0000-0000-0000-000000000001/defects/90000000-0000-0000-0000-000000000005.jpg', now() - interval '22 days'),
  ('90000000-0000-0000-0000-000000000006', null, '80000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000002',
   '40000000-0000-0000-0000-000000000001/defects/90000000-0000-0000-0000-000000000006.jpg', now() - interval '8 days');
