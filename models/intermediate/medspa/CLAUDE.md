# intermediate/medspa/ — business logic (ephemeral)

Reusable logic between staging and marts. **Materialized ephemeral** — these compile
inline into the marts and are never persisted as relations. They *can* still be tested
(dbt injects them as CTEs), and they cannot be made incremental.

| Model | Grain | Purpose |
|---|---|---|
| `int_appointments__completed` | 1 / completed appt | The `is_completed` filter. Revenue/AOV are computed from here because non-completed rows carry unreal revenue. |
| `int_appointments__snapshot` | **1 row total** | Global as-of refs: `asof_date` = max appt date (cohort maturity); `observation_years` = completed-activity span (visits-per-year). |
| `int_clients__lifecycle` | 1 / client | Cohort engine: anchor on appt #1, flag `returned_180/365` and `is_mature_180/365`. |
| `int_medspas__acquisition` | 1 / medspa | CAC, CPL, spend %, lead→customer — **from the medspa table** (see reconciliation note). |
| `int_medspas__retention` | 1 / medspa | Rebook rate, return rates, visits/yr — from completed-appt behavior; left-joined to the full medspa list (nulls = no activity). |
| `int_medspas__profitability` | 1 / medspa | AOV (gross) + net rev per appointment, completed only. |

## Why two revenue sources (do not "fix" this)

Acquisition/spend metrics use the **medspa table**; behavioral metrics use
**appointments**. The two do not reconcile — completed-appt net revenue is ~3% of the
medspa table's P12M revenue (appointments are a behavioral sample). See root `CLAUDE.md`.

## Why `observation_years`, not a trailing window

Completed activity ends ~2028-04-21 but `asof_date` is 2029-02-11; a trailing-12m
window at the horizon would be nearly empty. `avg_visits_per_year` divides by the
completed-activity span instead. `asof_date` is used only for cohort maturity.
