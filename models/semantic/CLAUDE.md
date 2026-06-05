# semantic/ — MetricFlow semantic layer

Exposes additive primitives for ad-hoc slicing on top of `fct_appointments`.

| File | What it is |
|---|---|
| `metricflow_time_spine.sql` | Calendar date spine (1 row/day, 2020→2035) using Snowflake's `generator` (no dbt_utils). Materialized as a table. |
| `metricflow_time_spine.yml` | Spine config (`time_spine.standard_granularity_column: date_day`) + unique/not_null tests. |
| `sem_appointments.yml` | The semantic model over `ref('fct_appointments')` — entities (appointment/medspa/client), dimensions, measures, and ratio metrics (`aov`, `rebook_at_checkout_rate`). |

## Notes

- `sem_appointments.yml` defines `semantic_models:` + `metrics:` — it is **not** a
  regular table model, so it has no `.sql` and no per-model column doc.
- Measures use `create_metric: true` so each additive measure is both queryable and
  referenceable by the ratio metrics (in dbt-core a ratio's numerator/denominator
  resolve to metrics, not measures).
- AOV here is gross-revenue-over-completed (`case when is_completed …`), matching the
  marts definition. Keep semantic metric definitions consistent with `marts/core`.
- The spine deliberately spans well beyond the data (completed activity ends 2028;
  `asof_date` 2029) so metric time-grain resolution never clips the range.
