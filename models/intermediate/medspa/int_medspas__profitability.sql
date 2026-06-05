-- Profitability per medspa, computed on completed appointments only.
--   aov                     = gross revenue per completed appointment (benchmarked).
--   net_rev_per_appointment = net revenue per completed appointment (margin signal,
--                             intentionally unbenchmarked).
with completed as (
    select * from {{ ref('int_appointments__completed') }}
)
select
    medspa_id,
    sum(gross_revenue) / nullif(count(*), 0) as aov,
    sum(net_revenue)   / nullif(count(*), 0) as net_rev_per_appointment
from completed
group by medspa_id
