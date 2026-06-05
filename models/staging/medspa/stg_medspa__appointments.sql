-- Prepared layer for appointments: rename, group columns by entity, and
-- normalize the rebooked flag to a boolean. One row per appointment.
--
-- ============================================================================
-- INCREMENTAL CONFIG (DISABLED)
-- ----------------------------------------------------------------------------
-- This transaction-grain staging model grows with every appointment (already
-- 400K+ rows) and is the natural incremental candidate at the staging layer.
-- Appointments mutate over their lifecycle (status Scheduled -> Completed,
-- revenue, rebook flag, next_appointment_at), so the correct strategy is a
-- `merge` on the appointment_id primary key, NOT append-only (append would miss
-- those updates) — the same shape as the downstream fct_appointments scaffold.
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
    unique_key='appointment_id',
    incremental_strategy='merge',
    on_schema_change='append_new_columns'
) }}
#}
with source as (

    select * from {{ source('medspa', 'appointments') }}

),

renamed as (

    select
        -- keys
        appointment_id,
        medspa_id,
        client_id,

        -- appointment attributes
        booking_flow,
        appointment_status,
        service_type,
        service_name,
        appointment_booked_date                  as appointment_booked_at,
        appointment_date                         as appointment_at,
        next_appointment_date                    as next_appointment_at,
        cast(rebooked_at_checkout as boolean)    as is_rebooked_at_checkout,

        -- client attributes
        client_status,
        client_appointment_number,
        client_marketing_channel,

        -- revenue
        gross_revenue,
        net_revenue,

        -- derived
        (appointment_status = 'Completed')       as is_completed

        -- INCREMENTAL DRIVER (DISABLED): surface the assumed record-modified
        -- timestamp so this model and its incremental consumers (fct_appointments)
        -- can filter on it. Uncomment together with the config and filter below.
        -- , updated_at

    from source

)

select * from renamed

-- INCREMENTAL FILTER (DISABLED) — depends on the assumed `updated_at` column.
-- On an incremental run, restrict to rows changed since the last build; the
-- merge above then upserts them on appointment_id. Commented out (remove the
-- Jinja-comment wrappers) because `updated_at` does not exist in the source yet.
{#
{% if is_incremental() %}
  where updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
{% endif %}
#}
