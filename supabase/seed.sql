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
-- 20 default phases (temporary list until the client confirms it, see #10)
-- ---------------------------------------------------------------------------
insert into public.phase (id, name, sort_order, is_default)
select
  ('30000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, name, n::integer, true
from unnest(array[
  'Site preparation',
  'Earthworks',
  'Foundations',
  'Structural frame',
  'Masonry',
  'Roofing',
  'Waterproofing',
  'Windows and doors',
  'Electrical installations',
  'Plumbing',
  'Heating and cooling',
  'Plastering',
  'Screed',
  'Facade',
  'Tiling',
  'Drywall',
  'Flooring',
  'Painting',
  'Furniture and finishing',
  'Landscaping'
]) with ordinality as p (name, n);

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
-- Existing projects with cover photos.
-- ---------------------------------------------------------------------------
insert into public.project (
  id, company_id, name, type, address, start_date, deadline, budget, material_budget, image_path
) values
  ('40000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001',
   'Liman 4 Residential Building', 'residential_building',
   'Bulevar despota Stefana 12, Novi Sad', '2026-03-01', '2027-04-30', 120000000, 45000000,
   '40000000-0000-0000-0000-000000000001/cover.jpg'),
  ('40000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001',
   'Zlatibor Family House', 'house',
   'Zlatibor, Čajetina', '2026-06-15', '2027-06-30', 18000000, 7000000,
   '40000000-0000-0000-0000-000000000002/cover.jpg');

insert into public.project_member (project_id, profile_id, is_lead) values
  ('40000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', true),
  ('40000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000003', true);

insert into public.project_phase (project_id, phase_id, sort_order)
select p.id, f.id, f.sort_order
from public.project p
cross join public.phase f
where f.is_default;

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
insert into public.contractor (company_id, name, trade, phone)
select '10000000-0000-0000-0000-000000000001', name, trade, phone
from (values
  ('Jovan Petrović', 'Tiling', '+381 60 000 0101'),
  ('Volt Ltd', 'Electrical', '+381 60 000 0102'),
  ('Termo Instal', 'Plumbing and heating', '+381 60 000 0103'),
  ('Plaster Team Ž.', 'Plastering and screed', '+381 60 000 0104'),
  ('Kovač Carpentry', 'Carpentry', '+381 60 000 0105')
) as c (name, trade, phone);
