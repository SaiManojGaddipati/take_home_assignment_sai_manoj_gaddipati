-- Reference dimension: performance thresholds per metric and medspa tier.
-- Grain: one row per (metric_name, medspa_tier). A surrogate key is built
-- because there is no single natural key. Thresholds are parsed numerics
-- (percents scaled to decimals) and carry a direction flag.
--
-- ============================================================================
-- INCREMENTAL CONFIG (DISABLED)
-- ----------------------------------------------------------------------------
-- A small, static reference table (14 rows). An incremental build would `merge`
-- on the medspa_benchmark_id surrogate, recomputing only the thresholds changed
-- since the last run. At this size full-refresh is clearly the better operational
-- choice; the scaffold is provided only for end-to-end parity now that the
-- staging layer is incremental-ready.
--
-- ASSUMPTION: relies on a record-updated / loaded-at timestamp (`updated_at`)
-- propagated from stg_medspa__benchmarks. That column does not exist in the
-- provided data, so the config, the surfaced `updated_at` column, and the
-- is_incremental() filter below are all commented out and the model runs as a
-- normal full-refresh table. To enable: surface `updated_at` through staging,
-- then uncomment the config, the `updated_at` line, and the filter (remove the
-- Jinja-comment wrappers).
-- ============================================================================
{#
{{ config(
    materialized='incremental',
    unique_key='medspa_benchmark_id',
    incremental_strategy='merge',
    on_schema_change='sync_all_columns'
) }}
#}
with benchmarks as (

    select * from {{ ref('stg_medspa__benchmarks') }}

)

select
    -- surrogate key over the composite natural grain
    md5(coalesce(metric_name, '') || '|' || coalesce(medspa_tier, '')) as medspa_benchmark_id,

    metric_category,
    metric_name,
    medspa_tier,
    is_percent,
    high_threshold,
    avg_threshold,
    low_threshold,
    higher_is_better

    -- INCREMENTAL DRIVER (DISABLED): propagate the assumed record-modified
    -- timestamp from staging so this model can filter on it. Uncomment together
    -- with the config and filter below.
    -- , updated_at

from benchmarks

-- INCREMENTAL FILTER (DISABLED) — depends on the assumed `updated_at` column.
-- On an incremental run, restrict to benchmark rows changed since the last build;
-- the merge above upserts them on medspa_benchmark_id. Commented out (remove the
-- Jinja-comment wrappers) because `updated_at` does not exist in the source yet.
{#
{% if is_incremental() %}
  where updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
{% endif %}
#}
