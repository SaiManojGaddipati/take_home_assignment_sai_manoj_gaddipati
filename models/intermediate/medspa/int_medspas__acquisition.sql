-- Acquisition efficiency, one row per medspa, sourced from the medspa table.
-- The appointment table is a behavioral sample and does not reconcile to
-- NET_REVENUE_P12M, so acquisition metrics come from the medspa table.
select
    medspa_id,
    medspa_tier,
    marketing_spend_p12m / nullif(new_customers_p12m, 0) as cac,  --blended cac as not all customers come from paid marketing; seo, word of mouth, etc
    marketing_spend_p12m / nullif(leads_p12m, 0)         as cpl,
    marketing_spend_p12m / nullif(net_revenue_p12m, 0)   as marketing_spend_pct_revenue,
    new_customers_p12m   / nullif(leads_p12m, 0)         as lead_to_customer_conversion
from {{ ref('stg_medspa__medspas') }}
