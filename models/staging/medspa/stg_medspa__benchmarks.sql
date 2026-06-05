-- Prepared layer for medspa benchmarks: performance thresholds per metric
-- and medspa tier. Fixes the misspelled source column `medspsa_tier` and
-- parses the raw string thresholds into numeric values (percents scaled to
-- decimals). Adds a direction flag so downstream banding knows whether a
-- higher or lower value is the better performer.
--
-- ============================================================================
-- INCREMENTAL CONFIG (DISABLED)
-- ----------------------------------------------------------------------------
-- This is a small, static reference table (one row per metric_name + tier), so
-- incremental materialization offers no real benefit — full-refresh is the right
-- operational choice. The scaffold is included only for parity with the other
-- staging models. The grain has no single natural key, so the `merge` uses a
-- composite unique_key (metric_name, medspa_tier).
--
-- ASSUMPTION: the source has NO record-updated / loaded-at timestamp. I am
-- assuming one exists (`updated_at`) to drive the incremental predicate. Because
-- that column does not actually exist in the provided data, the config, the
-- surfaced `updated_at` column, and the is_incremental() filter below are all
-- commented out so the model runs as a normal view. To enable: uncomment the
-- config, the `updated_at` line in the select, and the filter (remove the
-- Jinja-comment wrappers).
-- ============================================================================
{#
{{ config(
    materialized='incremental',
    unique_key=['metric_name', 'medspa_tier'],
    incremental_strategy='merge',
    on_schema_change='sync_all_columns'
) }}
#}
with source as (

    select * from {{ source('medspa', 'medspa_benchmarks') }}

),

renamed as (

    select
        metric_category,
        metric_name,
        medspsa_tier as medspa_tier,                           -- fix source typo (MEDSPSA -> MEDSPA)
        contains(high_performance_threshold, '%')              as is_percent,
        {{ parse_threshold('high_performance_threshold') }}    as high_threshold,
        {{ parse_threshold('average_performance_threshold') }} as avg_threshold,
        {{ parse_threshold('low_performance_threshold') }}     as low_threshold,
        case when metric_name in ('CAC', 'CPL') then false else true end as higher_is_better

        -- INCREMENTAL DRIVER (DISABLED): surface the assumed record-modified
        -- timestamp so this model can filter on it. Uncomment together with the
        -- config and filter below.
        -- , updated_at

    from source

)

select * from renamed

-- INCREMENTAL FILTER (DISABLED) — depends on the assumed `updated_at` column.
-- On an incremental run, restrict to benchmark rows changed since the last
-- build; the merge above upserts them on (metric_name, medspa_tier). Commented
-- out (remove the Jinja-comment wrappers) because `updated_at` does not exist in
-- the source yet.
{#
{% if is_incremental() %}
  where updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
{% endif %}
#}
