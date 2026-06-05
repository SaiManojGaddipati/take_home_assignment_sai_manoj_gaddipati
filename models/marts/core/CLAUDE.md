# marts/core/ — consumable product (tables)

The deliverable. Materialized as **tables**. Each model has its own `.yml`.

| Model | Grain | Purpose |
|---|---|---|
| `dim_medspas` | 1 / medspa | Attributes only (no measures). |
| `dim_medspa_benchmarks` | 1 / (metric_name, medspa_tier) | Reference dim; `md5` surrogate `medspa_benchmark_id`; parsed thresholds + `higher_is_better`. 14 rows. |
| `fct_appointments` | 1 / appointment | Transaction fact; additive `gross_revenue`/`net_revenue`; `medspa_tier`/`is_completed` denormalized for the semantic layer. Feeds nothing downstream except the semantic model. |
| `fct_medspa_performance` | 1 / medspa | **Wide KPI fact** — raw trailing snapshot (semi-additive) + derived acquisition/retention/profitability KPIs. Powers BI; feeds `metric_medspa_benchmark`. |
| `metric_medspa_benchmark` | 1 / (medspa, metric) | **Long, AI-queryable single source of truth** — 8 metric rows per medspa with value, tier thresholds, and a direction-aware `performance_band`. |

## Key joins & rules

- `metric_medspa_benchmark` unpivots `fct_medspa_performance` (8 metrics) and joins
  `dim_medspa_benchmarks` on `metric_name AND benchmark_tier in (medspa_tier, 'All')`.
  Only AOV & 180-Day Retention have tier-specific rows; the rest have one `'All'` row →
  exactly one match. `metric_category` is pulled from the benchmark, not hardcoded.
- `performance_band` comes from the `performance_band` macro (direction-aware via
  `higher_is_better`): High / Average / Low / Below, null when value/threshold missing.
- **Expected warn:** 3 medspas have a null `metric_value` (no completed activity / no
  mature cohort) → `severity: warn` on the not_null test. Green build, one warning.

## Materialization

All five carry a **disabled** incremental `merge` scaffold. The two dims use a simple
propagated `updated_at`; `metric_medspa_benchmark` mirrors `fct_medspa_performance`'s
affected-medspas + `source_updated_at` watermark pattern (all 8 metric rows of a medspa
must refresh together). Full-refresh is the better choice at these sizes — leave them
disabled unless `updated_at` is genuinely surfaced upstream. See `../../CLAUDE.md`.
