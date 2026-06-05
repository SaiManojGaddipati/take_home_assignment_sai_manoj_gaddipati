# models/ — modeling layers

Three layers, each materialized differently (see `dbt_project.yml`):

| Folder | Materialization | Grain / purpose |
|---|---|---|
| `staging/medspa/` | **view** | 1:1 cleanup of each raw source (rename, retype, fix typo, derive flags). |
| `intermediate/medspa/` | **ephemeral** | Reusable business logic; compiled inline into marts, not persisted. |
| `marts/core/` | **table** | `dim_*`, `fct_*`, `metric_*` — the consumable product. |
| `semantic/` | table + YAML | MetricFlow time spine + semantic model / metrics. |

## Authoring rules

- **One `.yml` per model**, named exactly after the model, sitting beside its `.sql`.
  Do not reintroduce grouped `_*__models.yml` files (they'd duplicate definitions).
  Sources are the exception: they live in `staging/medspa/_medspa__sources.yml`.
- Document **every column**; add tests at the layer that *owns* the column.
- Test idiom is dbt 1.11: `data_tests:` with an `arguments:` wrapper for parametrized
  generic tests (`relationships`, `accepted_values`, `dbt_utils.*`). Match existing files.
- Tests in use: native `unique` / `not_null` / `accepted_values` / `relationships`,
  plus `dbt_utils.unique_combination_of_columns` (compound grains) and
  `dbt_utils.accepted_range` (rates bounded [0,1]; costs/AOV/visits ≥ 0).
- `accepted_values` domains are **verified against the raw CSVs** — keep them exact.
- Ephemeral (intermediate) models **can** be tested; dbt injects them as CTEs.

## Incremental scaffolds (DISABLED everywhere)

Every materialized table model — and all three staging models — carries a
**commented-out** incremental `merge` scaffold in this exact shape:

1. an `INCREMENTAL CONFIG (DISABLED)` header comment explaining grain + strategy;
2. a Jinja-commented `{{ config(materialized='incremental', incremental_strategy='merge', unique_key=…) }}`;
3. a commented surfaced `, updated_at` driver column (or, for aggregate-derived
   tables like `metric_medspa_benchmark` / `fct_medspa_performance`, a noted
   `source_updated_at` watermark + affected-keys filter);
4. a Jinja-commented `{% if is_incremental() %} … {% endif %}` filter.

They are disabled because the source has **no record-modified timestamp**. To enable:
surface `updated_at` from the source through staging, then uncomment the config, the
`updated_at` line, and the filter (remove the `{# … #}` wrappers). Intermediate models
are ephemeral and cannot be incremental — they'd have to be materialized first.
For tables this small, full-refresh is the better operational choice; the scaffolds
exist for parity/illustration.
