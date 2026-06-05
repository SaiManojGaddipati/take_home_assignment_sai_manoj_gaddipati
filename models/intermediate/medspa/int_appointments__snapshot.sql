-- Global as-of reference, one row.
--   asof_date         = snapshot horizon (max appointment date), used for cohort maturity.
--   observation_years = span of completed-appointment activity in years, used for
--                       visits-per-year. A trailing window is intentionally NOT used:
--                       completed activity ends ~Apr 2028 while the horizon runs to
--                       Feb 2029, so a trailing-12m window would capture almost nothing.
select
    max(appointment_at)::date as asof_date,
    datediff('day',
        min(case when is_completed then appointment_at end),
        max(case when is_completed then appointment_at end)
    ) / 365.25 as observation_years
from {{ ref('stg_medspa__appointments') }}
