-- Cohort engine: one row per client. Anchors each client to their first
-- appointment (client_appointment_number = 1), then measures whether they
-- returned (a later *completed* appointment) within the 180-day and 365-day
-- windows, and whether each client is mature enough to have had a full window
-- to return before the snapshot horizon.
with appts as (
    select * from {{ ref('stg_medspa__appointments') }}
),
completed as (
    select * from {{ ref('int_appointments__completed') }}
),
snap as (
    select * from {{ ref('int_appointments__snapshot') }}
),

acquisition as (
    select
        client_id,
        medspa_id,
        appointment_at            as first_appointment_at,
        client_marketing_channel  as acquisition_channel
    from appts
    where client_appointment_number = 1
),
return_visit as (
    select
        a.client_id,
        min(c.appointment_at) as first_return_completed_at
    from acquisition a
    join completed c
      on c.client_id = a.client_id
     and c.appointment_at > a.first_appointment_at
    group by 1
),
visit_counts as (
    select client_id, count(*) as completed_visits
    from completed
    group by 1
)
select
    a.client_id,
    a.medspa_id,
    a.acquisition_channel,
    a.first_appointment_at,
    r.first_return_completed_at,
    coalesce(v.completed_visits, 0) as completed_visits,
    a.first_appointment_at <= dateadd('day', -180, s.asof_date) as is_mature_180,
    a.first_appointment_at <= dateadd('day', -365, s.asof_date) as is_mature_365,
    (r.first_return_completed_at is not null
        and r.first_return_completed_at <= dateadd('day', 180, a.first_appointment_at)) as returned_180,
    (r.first_return_completed_at is not null
        and r.first_return_completed_at <= dateadd('day', 365, a.first_appointment_at)) as returned_365
from acquisition a
left join return_visit r on r.client_id = a.client_id
left join visit_counts v on v.client_id = a.client_id
cross join snap s
