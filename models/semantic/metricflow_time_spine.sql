-- MetricFlow time spine: one row per calendar day. Required by dbt's semantic
-- layer to resolve metrics over time. Range generously covers the appointment
-- activity span (completed activity 2024 → 2028; snapshot horizon to 2029).
-- No dbt_utils dependency — uses Snowflake's generator (matches the repo's
-- "no packages" choice).
{{ config(materialized='table') }}

with days as (

    select dateadd('day', seq4(), '2020-01-01'::date) as date_day
    from table(generator(rowcount => 6000))   -- ~16.4 years from 2020-01-01

)

select date_day
from days
where date_day <= '2035-12-31'
