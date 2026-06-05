-- Retention / loyalty behavior, one row per medspa, from completed-appointment
-- behavior. Return rates use the acquisition-anchored cohorts in
-- int_clients__lifecycle, restricted to clients mature enough to have had a
-- full window to return. Left-joined onto the full medspa list so every medspa
-- gets a row (nulls flag a medspa with no qualifying activity).
with lifecycle as (select * from {{ ref('int_clients__lifecycle') }}),
completed as (select * from {{ ref('int_appointments__completed') }}),
snap as (select * from {{ ref('int_appointments__snapshot') }}),

rebook as (
    select
        medspa_id,
        avg(case when is_rebooked_at_checkout then 1.0 else 0.0 end) as rebook_at_checkout_rate
    from completed
    group by 1
),
visits as (
    select
        c.medspa_id,
        count(*) * 1.0
          / nullif(count(distinct c.client_id), 0)
          / nullif(max(s.observation_years), 0) as avg_visits_per_year
    from completed c
    cross join snap s
    group by c.medspa_id
),
ret12 as (
    select medspa_id, avg(case when returned_365 then 1.0 else 0.0 end) as return_rate_12m
    from lifecycle where is_mature_365 group by 1
),
ret180 as (
    select medspa_id, avg(case when returned_180 then 1.0 else 0.0 end) as retention_rate_180d
    from lifecycle where is_mature_180 group by 1
)
select
    m.medspa_id,
    rb.rebook_at_checkout_rate,
    v.avg_visits_per_year,
    r12.return_rate_12m,
    r180.retention_rate_180d
from {{ ref('stg_medspa__medspas') }} m
left join rebook rb   on rb.medspa_id   = m.medspa_id
left join visits v    on v.medspa_id    = m.medspa_id
left join ret12  r12  on r12.medspa_id  = m.medspa_id
left join ret180 r180 on r180.medspa_id = m.medspa_id
