-- Prepared layer for medspas: one row per medspa with trailing
-- revenue / marketing-spend / lead / new-customer metrics (3, 6, 12 months).
--
-- ============================================================================
-- INCREMENTAL CONFIG (DISABLED)
-- ----------------------------------------------------------------------------
-- One row per medspa whose trailing-window measures are periodically recomputed
-- upstream, so a medspa's row must be RECOMPUTED (not appended) whenever its
-- metrics change. The correct strategy is a `merge` on the medspa_id primary
-- key. For a table this small (1,400 rows) full-refresh is usually the better
-- operational choice; the scaffold is provided for parity with the appointments
-- grain and the marts facts.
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
    unique_key='medspa_id',
    incremental_strategy='merge',
    on_schema_change='sync_all_columns'
) }}
#}
with source as (

    select * from {{ source('medspa', 'medspas') }}

),

renamed as (

    select
        -- keys / attributes
        medspa_id,
        us_state_code,
        medspa_tier,
        months_since_launch,
        number_providers,

        -- net revenue (trailing)
        net_revenue_p3m,
        net_revenue_p6m,
        net_revenue_p12m,

        -- marketing spend (trailing)
        marketing_spend_p3m,
        marketing_spend_p6m,
        marketing_spend_p12m,

        -- leads (trailing)
        leads_p3m,
        leads_p6m,
        leads_p12m,

        -- new customers (trailing)
        new_customers_p3m,
        new_customers_p6m,
        new_customers_p12m

        -- INCREMENTAL DRIVER (DISABLED): surface the assumed record-modified
        -- timestamp so this model (and any incremental consumer) can filter on
        -- it. Uncomment together with the config and filter below.
        -- , updated_at

    from source

)

select * from renamed

-- INCREMENTAL FILTER (DISABLED) — depends on the assumed `updated_at` column.
-- On an incremental run, restrict to medspas changed since the last build; the
-- merge above upserts them on medspa_id. Commented out (remove the Jinja-comment
-- wrappers) because `updated_at` does not exist in the source yet.
{#
{% if is_incremental() %}
  where updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
{% endif %}
#}
