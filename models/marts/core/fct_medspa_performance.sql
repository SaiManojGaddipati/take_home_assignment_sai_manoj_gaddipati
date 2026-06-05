-- Wide performance fact: one row per medspa. Combines the raw trailing snapshot
-- measures (3/6/12-month — semi-additive, overlapping windows, do NOT sum across
-- periods) with derived KPIs (acquisition efficiency, retention, profitability).
-- Powers BI and feeds metric_medspa_benchmark. FK: medspa_id -> dim_medspas.
--
-- ============================================================================
-- INCREMENTAL CONFIG (DISABLED)
-- ----------------------------------------------------------------------------
-- NOTE ON GRAIN: this is a periodic-snapshot / aggregate fact (one row per
-- medspa) whose every KPI is a full-history aggregate (retention rates, AOV,
-- trailing windows). It cannot be appended to — a medspa's row must be fully
-- RECOMPUTED whenever any of its underlying appointments change. So an
-- incremental build here is a `merge` on medspa_id that recomputes only the
-- medspas with new/changed activity since the last run; it is not the clean
-- append that fct_appointments is, and for a table this small (one row per
-- medspa) full-refresh is often the better choice. The incremental scaffold is
-- provided for completeness.
--
-- ASSUMPTION: the source has NO record-updated / loaded-at timestamp. I am
-- assuming one exists upstream (`updated_at` on appointments) to identify which
-- medspas changed. Because that column does not actually exist in the provided
-- data, the config and the is_incremental() filter below are commented out so
-- the model runs as a normal full-refresh table. To enable: surface `updated_at`
-- through staging, then uncomment the config below (remove the Jinja-comment wrappers).
-- ============================================================================
{#
{{ config(
    materialized='incremental',
    unique_key='medspa_id',
    incremental_strategy='merge',
    on_schema_change='sync_all_columns'
) }}
#}
with attributes as (
    select * from {{ ref('dim_medspas') }}
),
medspas as (
    select * from {{ ref('stg_medspa__medspas') }}
),
acq as (select * from {{ ref('int_medspas__acquisition') }}),
ret as (select * from {{ ref('int_medspas__retention') }}),
pro as (select * from {{ ref('int_medspas__profitability') }})

select
    -- keys / attributes
    d.medspa_id,
    d.medspa_tier,
    d.us_state_code,
    d.months_since_launch,
    d.number_providers,

    -- raw trailing snapshot (semi-additive; overlapping windows)
    m.net_revenue_p3m,    m.net_revenue_p6m,    m.net_revenue_p12m,
    m.marketing_spend_p3m, m.marketing_spend_p6m, m.marketing_spend_p12m,
    m.leads_p3m,          m.leads_p6m,          m.leads_p12m,
    m.new_customers_p3m,  m.new_customers_p6m,  m.new_customers_p12m,

    -- acquisition efficiency (from the medspa table)
    acq.cac,
    acq.cpl,
    acq.marketing_spend_pct_revenue,
    acq.lead_to_customer_conversion,

    -- retention / loyalty (from appointment behavior)
    ret.rebook_at_checkout_rate,
    ret.return_rate_12m,
    ret.avg_visits_per_year,
    ret.retention_rate_180d,

    -- profitability (completed appointments only)
    pro.aov,
    pro.net_rev_per_appointment
from attributes d
left join medspas m on m.medspa_id = d.medspa_id
left join acq on acq.medspa_id = d.medspa_id
left join ret on ret.medspa_id = d.medspa_id
left join pro on pro.medspa_id = d.medspa_id

-- INCREMENTAL FILTER (DISABLED) — depends on the assumed `updated_at` column.
-- On an incremental run, recompute only medspas with appointment activity newer
-- than the last build; the merge above upserts those rows on medspa_id. Because
-- every KPI is a full-history aggregate, the filter selects affected medspas
-- (not individual rows). The high-water mark cannot come from this snapshot
-- relation (it carries no row-level timestamp), so the fact would also need to
-- persist a `source_updated_at` watermark column (max updated_at of its inputs)
-- to compare against. Commented out (remove the Jinja-comment wrappers) because
-- `updated_at` does not exist yet.
{#
{% if is_incremental() %}
  where d.medspa_id in (
      select medspa_id
      from {{ ref('stg_medspa__appointments') }}
      where updated_at > (select coalesce(max(source_updated_at), '1900-01-01') from {{ this }})
  )
{% endif %}
#}
