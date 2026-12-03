-- Gradim: initial schema.
-- Source of truth: dokumentacija/04-podatkovni-model.md (the English names are
-- mapped to the model names in dokumentacija/razvoj-lokalno.md).

-- ---------------------------------------------------------------------------
-- Company, users, projects
-- ---------------------------------------------------------------------------
create table public.company (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  created_at timestamptz not null default now()
);

create table public.profile (
  id         uuid primary key references auth.users (id) on delete cascade,
  company_id uuid not null references public.company (id),
  full_name  text not null,
  phone      text,
  role       text not null check (role in ('director', 'engineer')),
  push_token text,
  created_at timestamptz not null default now()
);

create table public.project (
  id              uuid primary key default gen_random_uuid(),
  company_id      uuid not null references public.company (id),
  name            text not null,
  type            text not null check (type in
                    ('residential_building', 'house', 'apartment_renovation', 'commercial_space')),
  address         text,
  status          text not null default 'active' check (status in ('active', 'completed')),
  start_date      date,
  deadline        date,
  completion_date date,
  budget          numeric(14, 2) check (budget >= 0),
  material_budget numeric(14, 2) check (material_budget >= 0),
  currency        text not null default 'RSD',
  image_path      text,
  created_at      timestamptz not null default now()
);

create table public.project_member (
  project_id uuid not null references public.project (id) on delete cascade,
  profile_id uuid not null references public.profile (id) on delete cascade,
  is_lead    boolean not null default false,
  primary key (project_id, profile_id)
);

-- ---------------------------------------------------------------------------
-- Phases
-- ---------------------------------------------------------------------------
create table public.phase (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  sort_order integer not null,
  is_default boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.project_phase (
  id            uuid primary key default gen_random_uuid(),
  project_id    uuid not null references public.project (id) on delete cascade,
  phase_id      uuid not null references public.phase (id),
  sort_order    integer not null,
  is_active     boolean not null default true,
  planned_start date,
  planned_end   date,
  started_on    date,
  ended_on      date,
  created_at    timestamptz not null default now(),
  unique (project_id, phase_id)
);

-- ---------------------------------------------------------------------------
-- Building structure
-- ---------------------------------------------------------------------------
create table public.floor (
  id         uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.project (id) on delete cascade,
  label      text not null,
  sort_order integer not null,
  created_at timestamptz not null default now(),
  unique (project_id, label)
);

create table public.apartment (
  id         uuid primary key default gen_random_uuid(),
  floor_id   uuid not null references public.floor (id) on delete cascade,
  label      text not null,
  created_at timestamptz not null default now(),
  unique (floor_id, label)
);

create table public.room_type (
  id         uuid primary key default gen_random_uuid(),
  name       text not null unique,
  is_common  boolean not null default false,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Contractors and tasks
-- ---------------------------------------------------------------------------
create table public.contractor (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  trade      text,
  phone      text,
  created_at timestamptz not null default now()
);

create table public.task (
  id               uuid primary key default gen_random_uuid(),
  project_phase_id uuid not null references public.project_phase (id) on delete cascade,
  scope            text not null check (scope in ('building', 'floor', 'apartments')),
  floor_id         uuid references public.floor (id),
  room_type_id     uuid references public.room_type (id) on delete set null,
  contractor_id    uuid references public.contractor (id) on delete set null,
  activity         text not null,
  status           text not null default 'not_started'
                     check (status in ('not_started', 'in_progress', 'completed')),
  due_date         date,
  agreed_price     numeric(14, 2) check (agreed_price >= 0),
  created_at       timestamptz not null default now(),
  -- floor_id is set exactly when the task covers one floor
  check ((scope = 'floor') = (floor_id is not null))
);

-- Used only when task.scope = 'apartments'
create table public.task_apartment (
  task_id      uuid not null references public.task (id) on delete cascade,
  apartment_id uuid not null references public.apartment (id) on delete cascade,
  primary key (task_id, apartment_id)
);

-- ---------------------------------------------------------------------------
-- Defects and photos
-- ---------------------------------------------------------------------------
create table public.defect (
  id            uuid primary key default gen_random_uuid(),
  task_id       uuid not null references public.task (id) on delete cascade,
  apartment_id  uuid references public.apartment (id) on delete set null,
  room_type_id  uuid references public.room_type (id) on delete set null,
  contractor_id uuid references public.contractor (id) on delete set null,
  reported_by   uuid references public.profile (id) on delete set null,
  code          text not null unique,
  severity      text not null default 'medium'
                  check (severity in ('low', 'medium', 'high', 'critical')),
  status        text not null default 'open'
                  check (status in ('open', 'reported', 'in_repair', 'resolved')),
  note          text,
  created_at    timestamptz not null default now()
);

create table public.defect_event (
  id         uuid primary key default gen_random_uuid(),
  defect_id  uuid not null references public.defect (id) on delete cascade,
  new_status text check (new_status in ('open', 'reported', 'in_repair', 'resolved')),
  entry      text,
  created_at timestamptz not null default now()
);

create table public.photo (
  id           uuid primary key default gen_random_uuid(),
  task_id      uuid references public.task (id) on delete cascade,
  defect_id    uuid references public.defect (id) on delete cascade,
  author_id    uuid references public.profile (id) on delete set null,
  storage_path text not null,
  created_at   timestamptz not null default now(),
  check (num_nonnulls(task_id, defect_id) >= 1)
);

-- ---------------------------------------------------------------------------
-- Calendar and material
-- ---------------------------------------------------------------------------
create table public.appointment (
  id            uuid primary key default gen_random_uuid(),
  project_id    uuid not null references public.project (id) on delete cascade,
  task_id       uuid references public.task (id) on delete set null,
  contractor_id uuid references public.contractor (id) on delete set null,
  type          text not null check (type in ('arrival', 'delivery', 'inspection')),
  starts_at     timestamptz not null,
  ends_at       timestamptz,
  status        text not null default 'scheduled'
                  check (status in ('scheduled', 'arrived', 'no_show')),
  created_at    timestamptz not null default now(),
  check (ends_at is null or ends_at >= starts_at)
);

create table public.material (
  id           uuid primary key default gen_random_uuid(),
  project_id   uuid not null references public.project (id) on delete cascade,
  name         text not null,
  category     text,
  unit         text not null,
  unit_price   numeric(14, 2) check (unit_price >= 0),
  min_quantity numeric(12, 2) check (min_quantity >= 0),
  created_at   timestamptz not null default now()
);

-- Stock is not stored: order + extra_purchase - consumption - return
create table public.material_movement (
  id          uuid primary key default gen_random_uuid(),
  material_id uuid not null references public.material (id) on delete cascade,
  task_id     uuid references public.task (id) on delete set null,
  type        text not null check (type in ('order', 'extra_purchase', 'consumption', 'return')),
  quantity    numeric(12, 2) not null check (quantity > 0),
  created_at  timestamptz not null default now()
);

create table public.material_request (
  id               uuid primary key default gen_random_uuid(),
  material_id      uuid not null references public.material (id) on delete cascade,
  project_id       uuid not null references public.project (id) on delete cascade,
  task_id          uuid references public.task (id) on delete set null,
  created_by       uuid references public.profile (id) on delete set null,
  approved_by      uuid references public.profile (id) on delete set null,
  supplier         text,
  quantity         numeric(12, 2) not null check (quantity > 0),
  status           text not null default 'pending'
                     check (status in ('pending', 'approved', 'rejected', 'delivered')),
  approved_at      timestamptz,
  rejection_reason text,
  created_at       timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Indexes on foreign keys not already covered by a primary key or unique index
-- ---------------------------------------------------------------------------
create index on public.profile (company_id);
create index on public.project (company_id);
create index on public.project_member (profile_id);
create index on public.project_phase (phase_id);
create index on public.task (project_phase_id);
create index on public.task (floor_id);
create index on public.task (room_type_id);
create index on public.task (contractor_id);
create index on public.task_apartment (apartment_id);
create index on public.defect (task_id);
create index on public.defect (apartment_id);
create index on public.defect (room_type_id);
create index on public.defect (contractor_id);
create index on public.defect (reported_by);
create index on public.defect_event (defect_id);
create index on public.photo (task_id);
create index on public.photo (defect_id);
create index on public.photo (author_id);
create index on public.appointment (project_id);
create index on public.appointment (task_id);
create index on public.appointment (contractor_id);
create index on public.material (project_id);
create index on public.material_movement (material_id);
create index on public.material_movement (task_id);
create index on public.material_request (material_id);
create index on public.material_request (project_id);
create index on public.material_request (task_id);
create index on public.material_request (created_by);
create index on public.material_request (approved_by);

-- ---------------------------------------------------------------------------
-- View: expands "whole building" and "floor" tasks into individual apartments
-- ---------------------------------------------------------------------------
create view public.task_by_apartment
with (security_invoker = true) as
select t.id as task_id, ta.apartment_id
from public.task t
join public.task_apartment ta on ta.task_id = t.id
where t.scope = 'apartments'
union all
select t.id, a.id
from public.task t
join public.apartment a on a.floor_id = t.floor_id
where t.scope = 'floor'
union all
select t.id, a.id
from public.task t
join public.project_phase pp on pp.id = t.project_phase_id
join public.floor f on f.project_id = pp.project_id
join public.apartment a on a.floor_id = f.id
where t.scope = 'building';

-- ---------------------------------------------------------------------------
-- Access rights (TEMPORARY)
-- Signed-in users can read everything, nobody can write from the app, anonymous
-- users get nothing. Feature issues replace these with role-based policies.
-- ---------------------------------------------------------------------------
revoke all on all tables in schema public from anon;
grant select, insert, update, delete on all tables in schema public
  to authenticated, service_role;

do $$
declare
  t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
    execute format(
      'create policy temp_read_authenticated on public.%I for select to authenticated using (true)',
      t);
  end loop;
end
$$;
