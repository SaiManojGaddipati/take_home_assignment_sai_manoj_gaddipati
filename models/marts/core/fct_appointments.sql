-- Transaction fact: one row per appointment.
-- FKs: medspa_id -> dim_medspas; client_id is a degenerate key (no client
-- source table is provided, so client attributes stay denormalized here).
-- Measures (gross_revenue, net_revenue) are fully additive. medspa_tier is
-- denormalized and is_completed is carried so the semantic layer can slice.
--
-- ============================================================================
-- INCREMENTAL CONFIG (DISABLED)
-- ----------------------------------------------------------------------------
-- This is the natural incremental candidate: a transaction grain that grows
-- with every appointment (already 400K+ rows). Incrementalizing it means each
-- run processes only new/changed appointments instead of rebuilding the whole
-- table.
--
-- Appointments mutate over their lifecycle (status Scheduled -> Completed,
-- revenue, rebook flag, next_appointment_at), so the correct strategy is a
-- `merge` on the appointment_id primary key, NOT append-only (append would miss
-- those updates).
--
-- ASSUMPTION: the source has NO record-updated / loaded-at timestamp. I am
-- assuming one exists upstream (referred to below as `updated_at`) to drive the
-- incremental predicate. Because that column does not actually exist in the
-- provided data, the config and the is_incremental() filter below are commented
-- out so the model runs as a normal full-refresh table. To enable: surface
-- `updated_at` through stg_medspa__appointments (and add it to the select list
-- below), then uncomment the config below (remove the Jinja-comment wrappers).
-- ============================================================================
{#
{{ config(
    materialized='incremental',
    unique_key='appointment_id',
    incremental_strategy='merge',
    on_schema_change='append_new_columns'
) }}
#}
with appointments as (

    select * from {{ ref('stg_medspa__appointments') }}

),

medspas as (

    select medspa_id, medspa_tier from {{ ref('dim_medspas') }}

)

select
    -- keys
    a.appointment_id,        -- degenerate dimension / PK
    a.medspa_id,             -- FK -> dim_medspas
    m.medspa_tier,           -- denormalized for slicing
    a.client_id,             -- degenerate key (no client dimension)

    -- appointment descriptors (degenerate dimensions)
    a.booking_flow,
    a.appointment_status,
    a.is_completed,
    a.service_type,
    a.service_name,
    a.appointment_booked_at,
    a.appointment_at,
    a.next_appointment_at,
    a.is_rebooked_at_checkout,

    -- client descriptors (denormalized — no client dimension available)
    a.client_status,
    a.client_appointment_number,
    a.client_marketing_channel,

    -- measures (additive)
    a.gross_revenue,
    a.net_revenue
from appointments a
left join medspas m on m.medspa_id = a.medspa_id

-- INCREMENTAL FILTER (DISABLED) — depends on the assumed `updated_at` column.
-- On an incremental run, restrict to rows changed since the last build; the
-- merge above then upserts them on appointment_id. Commented out (remove the
-- Jinja-comment wrappers) because `updated_at` does not exist in the source yet.
{#
{% if is_incremental() %}
  where a.updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
{% endif %}
#}
