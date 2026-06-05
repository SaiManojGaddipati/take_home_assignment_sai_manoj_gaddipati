# macros/

Two small, project-specific macros. No dbt_utils dependency here (dbt_utils is used
only for tests, see `packages.yml`).

| Macro | Used by | What it does |
|---|---|---|
| `parse_threshold(col)` | `stg_medspa__benchmarks` | Strips `%`, casts to double via `try_to_double`, and scales percent thresholds to decimals (`/100`). Turns the raw string benchmark thresholds into numerics. |
| `performance_band(value, high, avg, low, higher_is_better)` | `metric_medspa_benchmark` | Single direction-aware `case` → `High` / `Average` / `Low` / `Below`. Returns NULL when `value` or `high` is NULL. When `higher_is_better` is FALSE (CAC, CPL) the comparison inverts, because their thresholds descend (low numeric = high performer). |

## Conventions

- Args are passed as **quoted column/expression strings** from the model and emitted
  inline (e.g. `{{ performance_band('u.metric_value', 'b.high_threshold', …) }}`).
- Keep macros pure SQL-generating and side-effect free; no `ref`/`source` inside.
- If you change a macro's output shape, re-check the consuming model's `.yml`
  (`accepted_values` on `performance_band`; `not_null` on the parsed thresholds).
