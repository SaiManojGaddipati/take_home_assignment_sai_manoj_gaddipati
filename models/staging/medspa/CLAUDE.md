# staging/medspa/ — prepared layer (views)

1:1 with the three raw `medspa` sources. Cleanup only — no business logic, no joins
beyond the source. Materialized as **views**.

| Model | Grain | Notes |
|---|---|---|
| `stg_medspa__appointments` | 1 row / appointment | Dates → `_at`; `rebooked_at_checkout` → boolean `is_rebooked_at_checkout`; derives `is_completed`. 400,200 rows. |
| `stg_medspa__medspas` | 1 row / medspa | Trailing 3/6/12m revenue, spend, leads, new-customers (semi-additive — overlapping windows, don't sum across periods). 1,400 rows. |
| `stg_medspa__benchmarks` | 1 row / (metric_name, medspa_tier) | Fixes source typo `medspsa_tier`→`medspa_tier`; parses string thresholds → numerics via `parse_threshold` (percents → decimals); adds `higher_is_better` (FALSE for CAC/CPL). 14 rows. |

## Conventions

- CTE style: `with source as (select * from {{ source('medspa', …) }}), renamed as (…) select * from renamed`.
- Each model has its own `.yml`; column domains in `accepted_values` are verified against `full_files/` (e.g. `booking_flow` = chat bot/client/front desk/front desk service/provider; tiers = Momentum/Silver/Gold/Enterprise).
- `_medspa__sources.yml` holds the three source definitions (kept deliberately minimal — keys only).
- All three models carry a **disabled** incremental `merge` scaffold (assumed `updated_at`). See `../../CLAUDE.md`.

## Data caveats that originate here

- `client_status` is `'new'` only on acquisition rows (appt #1); blank otherwise — left untested on purpose (blank may load as NULL or '').
- `client_marketing_channel` populated only on acquisition rows.
- Revenue is carried raw for all statuses; the "completed only" rule is applied **downstream** in `int_appointments__completed`, not here.
