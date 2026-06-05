# mx — Moxie Medspa Performance (dbt + Snowflake)

A dbt project that turns three raw medspa tables into an analytics product: two
marts (`fct_medspa_performance` wide KPI fact + `metric_medspa_benchmark` long,
AI-queryable benchmark table) plus a MetricFlow semantic layer. Static synthetic
data — one full `dbt build` reproduces everything (no snapshots, no freshness).

## How to run

- dbt lives in the project venv: **`.venv/bin/dbt <cmd>`** (dbt-core 1.11, dbt-snowflake 1.11).
- Profile is `mx`, target `dev` → Snowflake schemas `…analytics_engineer_case_staging` / `_marts`.
- Common: `.venv/bin/dbt build` (all models + tests), `dbt build -s staging`, `dbt parse` (offline validate), `dbt deps` (after editing `packages.yml`).
- `packages.yml` pins `dbt_utils` (used for `unique_combination_of_columns` + `accepted_range`).

> **Secret:** `profiles.yml` is gitignored and holds a live Snowflake Programmatic
> Access Token in the `password:` field. Never commit it, never echo the token,
> rotate if exposed. See `connect.md`. `run_dbt.py` is a fallback MFA wrapper only.

## ⚠️ Reconciliation discrepancies & data caveats (read before trusting any number)

The two transactional sources describe **different populations** and do **not**
reconcile. The model is built around this. All figures verified against the raw
CSVs in `full_files/`.

1. **Appointments ≠ medspa-table revenue — they are not the same ledger.** Summing
   appointment revenue does NOT tie out to the medspa table's `NET_REVENUE_P12M`.
   - Completed-appointment net revenue: **$37.7M** (all 400,200 appts, gross/net incl. non-completed: $190.2M over ~5 years).
   - Medspa table `NET_REVENUE_P12M` (sum): **$1.324B** — i.e. completed-appointment net is **~3%** of one medspa-table year.
   - **Consequence:** acquisition / spend / lead metrics (CAC, CPL, spend %, conversion)
     come from the **medspa table**; behavioral metrics (rebook, return, visits, AOV)
     come from **appointments**. Do not sum appointments to get medspa revenue.
2. **Raw revenue on non-completed appointments is not real revenue.** Cancelled /
   No Show / Scheduled / Confirmed rows all carry full revenue in the source. So
   revenue & AOV use **completed appointments only** (`is_completed`).
3. **Status is ~20% uniform (synthetic), so completion rate carries no signal** and
   is **excluded from recommendations**. Counts: Completed 79,681 · No Show 80,292 ·
   Confirmed 80,273 · Cancelled 80,129 · Scheduled 79,825 (of 400,200).
4. **Time-horizon gap.** Appointment dates run 2024-01-04 → **2029-02-11**
   (`asof_date` = max appt date, used for cohort maturity), but **completed**
   activity ends **2028-04-21**. A trailing-12m window ending at `asof_date` would
   capture almost no completed appointments — so visits-per-year uses
   `observation_years` (completed span ≈ **4.3 yr**, 2024-01-06 → 2028-04-21), not a
   trailing window.
5. **Retention is acquisition-anchored.** All 193,766 distinct clients have exactly
   one appointment-#1 row, so anchoring on `client_appointment_number = 1` loses no one.
6. **Marketing channel = acquisition channel.** Populated only on the 193,766
   appt-#1 rows (`client_status = 'new'`); blank on every later appointment.
7. **AOV uses gross** (tier medians track the benchmark *averages*; net does not).
   Net revenue per appointment is kept separately as an unbenchmarked margin signal.
8. **Marketing Spend % of Revenue: `higher_is_better = TRUE`** (benchmark thresholds
   ascend 5/8/13%) — in deliberate tension with CAC/CPL (`higher_is_better = FALSE`,
   thresholds descend). Frame spend % as a growth-investment signal, not efficiency.
9. **Benchmark tier coverage is uneven.** Only AOV and 180-Day Retention have
   tier-specific rows; the other six metrics have a single `'All'` row. The join is
   `metric_name AND benchmark_tier in (medspa_tier, 'All')` → exactly one match.
10. **Source typo fixed:** raw column `medspsa_tier` → `medspa_tier` (in staging).
11. **3 medspas have a null `metric_value`** (no completed activity / no mature
    cohort). This is expected and surfaces as a `severity: warn` on
    `not_null_metric_medspa_benchmark_metric_value` — the one warning in a green build.

## Conventions

- Layers: `staging/` (views) → `intermediate/` (**ephemeral**) → `marts/` (tables).
- Naming: `stg_<source>__<entity>`, `int_<entity>__<verb>`, `dim_*` / `fct_*` / `metric_*`. Source is `medspa`.
- Dates renamed `_at`; booleans prefixed `is_`. CTE style: `with source/renamed … select * from renamed`.
- **One YAML per model**, named after the model, beside the `.sql` (not grouped files). Sources stay in `_medspa__sources.yml`.
- dbt 1.11 test idiom: `data_tests:` (not `tests:`) with the `arguments:` wrapper for parametrized tests.
- Surrogate keys: `md5(coalesce(a,'') || '|' || coalesce(b,''))`.
- **Incremental scaffolds are present but DISABLED** on every materialized table model
  (and staging), commented out because the source has no `updated_at` timestamp. See
  `models/CLAUDE.md`. Don't "enable" them without first surfacing `updated_at`.

## Build order

sources → staging → (int_appointments__completed, __snapshot) → int_clients__lifecycle
→ the three int_medspas__* → dim_medspas / dim_medspa_benchmarks / fct_appointments
→ fct_medspa_performance → metric_medspa_benchmark → semantic.

## Where things are documented

- `implementation_plan.md` — full build spec & locked decisions. `auto_decisions.md`, `README.md`, `connect.md` — context & setup.
- Per-folder `CLAUDE.md` files carry layer-specific guidance.
