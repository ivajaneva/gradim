-- Intentional change from the original #22 example: building titles always
-- start with "Entire building". Keep phase_name separate for grouping.
create view public.task_overview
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
  apartments.labels as apartment_labels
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

revoke all on public.task_overview from public, anon, authenticated;
grant select on public.task_overview to authenticated;
