-- Canonical, AI-queryable single source of truth: one row per medspa per
-- benchmarked metric, with value, tier thresholds, and direction-aware band.
-- Joins the parsed dim_medspa_benchmarks (not staging) and pulls metric_category
-- from the benchmark to avoid hardcoding. The benchmark join matches on
-- metric_name and benchmark_tier in (medspa_tier, 'All'); no metric has both a
-- tier-specific and an 'All' row, so this yields exactly one match per row.
--
-- ============================================================================
-- INCREMENTAL CONFIG (DISABLED)
-- ----------------------------------------------------------------------------
-- Long table — 8 metric rows per medspa, unpivoted from fct_medspa_performance.
-- An incremental build is a `merge` on the medspa_metric_id surrogate. Because
-- every metric row is derived from the medspa's (full-history) performance row,
-- a change to that row must refresh ALL 8 of the medspa's metric rows together,
-- so the filter below selects affected medspas (not individual rows) — the same
-- shape as the fct_medspa_performance scaffold. For a table this small
-- (11,200 rows) full-refresh is the better operational choice; the scaffold is
-- provided only for end-to-end parity.
--
-- ASSUMPTION: the source has NO record-updated / loaded-at timestamp. I am
-- assuming one exists (`updated_at`) propagated to fct_medspa_performance to
-- identify which medspas changed. The high-water mark cannot come from the
-- unpivoted rows directly, so this model would also need to persist a
-- `source_updated_at` watermark column (max updated_at of its inputs) to compare
-- against. Because `updated_at` does not actually exist, the config and the
-- is_incremental() filter below are commented out and the model runs as a normal
-- full-refresh table. To enable: surface `updated_at` upstream (and a
-- `source_updated_at` watermark here), then uncomment the config and the filter
-- (remove the Jinja-comment wrappers).
-- ============================================================================
{#
{{ config(
    materialized='incremental',
    unique_key='medspa_metric_id',
    incremental_strategy='merge',
    on_schema_change='sync_all_columns'
) }}
#}
with perf as (
    select * from {{ ref('fct_medspa_performance') }}
),
bench as (
    select * from {{ ref('dim_medspa_benchmarks') }}
),

unpivoted as (
    select medspa_id, medspa_tier, 'CAC'                            as metric_name, cac                         as metric_value from perf
    union all
    select medspa_id, medspa_tier, 'CPL',                            cpl                         from perf
    union all
    select medspa_id, medspa_tier, 'Marketing Spend (% of Revenue)', marketing_spend_pct_revenue from perf
    union all
    select medspa_id, medspa_tier, 'Rebook at Checkout Rate',        rebook_at_checkout_rate     from perf
    union all
    select medspa_id, medspa_tier, '12-Month Patient Return Rate',   return_rate_12m             from perf
    union all
    select medspa_id, medspa_tier, 'Average Visits per Year',        avg_visits_per_year         from perf
    union all
    select medspa_id, medspa_tier, '180-Day Retention Rate',         retention_rate_180d         from perf
    union all
    select medspa_id, medspa_tier, 'AOV',                            aov                         from perf
)
select
    md5(u.medspa_id::varchar || '|' || u.metric_name) as medspa_metric_id,
    u.medspa_id,
    u.medspa_tier,
    b.metric_category,
    u.metric_name,
    u.metric_value,
    b.high_threshold,
    b.avg_threshold,
    b.low_threshold,
    b.is_percent,
    b.higher_is_better,
    {{ performance_band('u.metric_value', 'b.high_threshold', 'b.avg_threshold', 'b.low_threshold', 'b.higher_is_better') }} as performance_band
from unpivoted u
left join bench b
  on b.metric_name = u.metric_name
 and b.medspa_tier in (u.medspa_tier, 'All')

-- INCREMENTAL FILTER (DISABLED) — depends on the assumed `updated_at` column.
-- On an incremental run, recompute only medspas whose performance row changed
-- since the last build; the merge above upserts all of their metric rows on
-- medspa_metric_id. Commented out (remove the Jinja-comment wrappers) because
-- `updated_at` does not exist in the source yet.
{#
{% if is_incremental() %}
  where u.medspa_id in (
      select medspa_id
      from {{ ref('fct_medspa_performance') }}
      where updated_at > (select coalesce(max(source_updated_at), '1900-01-01') from {{ this }})
  )
{% endif %}
#}
