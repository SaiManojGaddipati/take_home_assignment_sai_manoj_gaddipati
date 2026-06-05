-- Dimension: one row per medspa.
-- Descriptive / slowly-changing context only — the trailing performance
-- measures are modeled separately in fct_medspa_performance.
--
-- ============================================================================
-- INCREMENTAL CONFIG (DISABLED)
-- ----------------------------------------------------------------------------
-- One row per medspa, so an incremental build is a `merge` on medspa_id that
-- recomputes only the medspas whose staging row changed since the last run. For
-- a table this small (1,400 rows) full-refresh is the better operational choice;
-- the scaffold is provided only for end-to-end parity now that the staging layer
-- is incremental-ready.
--
-- ASSUMPTION: relies on a record-updated / loaded-at timestamp (`updated_at`)
-- propagated from stg_medspa__medspas. That column does not exist in the provided
-- data, so the config, the surfaced `updated_at` column, and the is_incremental()
-- filter below are all commented out and the model runs as a normal full-refresh
-- table. To enable: surface `updated_at` through staging, then uncomment the
-- config, the `updated_at` line, and the filter (remove the Jinja-comment wrappers).
-- ============================================================================
{#
{{ config(
    materialized='incremental',
    unique_key='medspa_id',
    incremental_strategy='merge',
    on_schema_change='sync_all_columns'
) }}
#}
with medspas as (

    select * from {{ ref('stg_medspa__medspas') }}

)

select
    medspa_id,            -- natural key
    us_state_code,
    medspa_tier,
    months_since_launch,
    number_providers

    -- INCREMENTAL DRIVER (DISABLED): propagate the assumed record-modified
    -- timestamp from staging so this model can filter on it. Uncomment together
    -- with the config and filter below.
    -- , updated_at

from medspas

-- INCREMENTAL FILTER (DISABLED) — depends on the assumed `updated_at` column.
-- On an incremental run, restrict to medspas changed since the last build; the
-- merge above upserts them on medspa_id. Commented out (remove the Jinja-comment
-- wrappers) because `updated_at` does not exist in the source yet.
{#
{% if is_incremental() %}
  where updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
{% endif %}
#}
