# mx — Moxie Medspa Performance

A dbt + Snowflake analytics project that turns **three raw medspa tables** into a
decision-ready analytics product: a wide KPI fact, a long, AI-queryable benchmark
table, and a MetricFlow semantic layer. The data is static and synthetic, so a
single `dbt build` reproduces the entire product end to end — no snapshots, no
freshness checks.

The project is also a worked example of **AI-enabled analytics engineering**:
layered `CLAUDE.md` context files, a purpose-built dbt agent, and project skills
let Claude Code understand the model, its conventions, and its data caveats well
enough to extend it safely.

---

## What it does

```
                 RAW (Snowflake)                TRANSFORM (dbt)              CONSUME
  ┌───────────────────────────────┐   ┌──────────────────────────┐   ┌──────────────────────┐
  │ medspa.appointments           │   │ staging   (views)        │   │ fct_medspa_          │
  │ medspa.medspas                │ → │ intermediate (ephemeral) │ → │   performance        │
  │ medspa.medspa_benchmarks      │   │ marts     (tables)       │   │ metric_medspa_       │
  └───────────────────────────────┘   │ semantic  (MetricFlow)   │   │   benchmark          │
                                       └──────────────────────────┘   │ + semantic layer     │
                                                                       └──────────────────────┘
```

### Inputs — three raw tables (source `medspa`)

| Table               | Grain                       | What it carries |
|---------------------|-----------------------------|-----------------|
| `appointments`      | one row per appointment     | revenue + client context (used for **behavioral** metrics: rebook, return, visits, AOV) |
| `medspas`           | one row per medspa          | trailing revenue / marketing / lead metrics (used for **acquisition** metrics: CAC, CPL, spend %, conversion) |
| `medspa_benchmarks` | one row per metric × tier   | performance thresholds by metric and medspa tier |

> ⚠️ The two transactional sources describe **different populations and do not
> reconcile** — completed-appointment net revenue is ~3% of one medspa-table year.
> The model is deliberately built around this. See the *Data caveats* section of
> the root [`CLAUDE.md`](CLAUDE.md) before trusting any number.

### Final outputs — the marts

- **`fct_medspa_performance`** — a **wide KPI fact**, one row per medspa, with every
  metric as a column. The human-facing performance table.
- **`metric_medspa_benchmark`** — a **long, AI-queryable benchmark table**: one row
  per medspa × metric, each joined to its benchmark tier and tagged with a
  `higher_is_better` direction flag. Designed for natural-language / LLM querying.
- **MetricFlow semantic layer** (`models/semantic/`) — measures and dimensions over
  the fact, so metrics are defined once and queried consistently.

### Layers & build order

`staging/` (views) → `intermediate/` (ephemeral) → `marts/` (tables) → `semantic/`.

```
sources → staging → int_appointments__{completed,snapshot} → int_clients__lifecycle
→ int_medspas__{acquisition,profitability,retention}
→ dim_medspas / dim_medspa_benchmarks / fct_appointments
→ fct_medspa_performance → metric_medspa_benchmark → semantic
```

---

## AI-enabled development

Three mechanisms give Claude or any LLM context to work accurately:

### 1. Layered `CLAUDE.md` context files

Every layer carries its own `CLAUDE.md`, so guidance is local to where the work
happens. Claude loads the relevant ones automatically:

| File | Scope |
|------|-------|
| [`CLAUDE.md`](CLAUDE.md) | project overview, how to run, **reconciliation discrepancies & data caveats**, conventions |
| [`models/CLAUDE.md`](models/CLAUDE.md) | model-wide rules (incremental scaffolds, naming) |
| [`models/staging/medspa/CLAUDE.md`](models/staging/medspa/CLAUDE.md) | staging conventions |
| [`models/intermediate/medspa/CLAUDE.md`](models/intermediate/medspa/CLAUDE.md) | intermediate (ephemeral) layer |
| [`models/marts/core/CLAUDE.md`](models/marts/core/CLAUDE.md) | mart grain, keys, benchmark join |
| [`models/semantic/CLAUDE.md`](models/semantic/CLAUDE.md) | MetricFlow semantic layer |
| [`macros/CLAUDE.md`](macros/CLAUDE.md) | macro conventions |

### 2. The `dbt-modeler` agent

A purpose-built agent ([`.claude/agents/dbt-modeler.md`](.claude/agents/dbt-modeler.md))
that adds or modifies a model in this project. It reads the `CLAUDE.md` files for
context, works interactively to gather requirements, respects the staging →
intermediate → marts layering, writes the per-model `.yml` with tests, honors the
documented reconciliation rules, and validates with dbt.

### 3. Project skills

Reusable skills in `.claude/skills/` encode recurring analyst tasks:

- **`describe-project`** — synthesizes a readable overview of the project from its `CLAUDE.md` files.
- **`list-reconciliation-discrepancies`** — lists every data caveat and where the two sources disagree, re-verifiable against the raw CSVs.
- **`verify-metric-logic`** — traces a metric's formula through every layer, checks the benchmark join and direction flag, and flags relevant data issues.

---

## How to run

dbt lives in the project venv (dbt-core 1.11, dbt-snowflake 1.11):

```bash
.venv/bin/dbt build          # all models + tests
.venv/bin/dbt build -s staging
.venv/bin/dbt parse          # offline validation
.venv/bin/dbt deps           # after editing packages.yml
```

Profile is `mx`, target `dev` → Snowflake schemas
`…analytics_engineer_case_staging` / `_marts`. `packages.yml` pins `dbt_utils`.

> **Secret:** `profiles.yml` is gitignored and holds a live Snowflake Programmatic
> Access Token. Never commit it, never echo the token, rotate if exposed. See
> [`connect.md`](connect.md). `run_dbt.py` is a fallback MFA wrapper only.

### Snowflake MCP server

A read-only Snowflake MCP server is registered in `.mcp.json` (project scope),
restricted by `.mcp/snowflake_mcp_config.yaml`, so Claude Code can query the
warehouse directly. To enable:

---

## Where things are documented

- [`CLAUDE.md`](CLAUDE.md) — project overview, run instructions, data caveats, conventions (the source of truth).
- [`implementation_plan.md`](implementation_plan.md) — full build spec & locked decisions.
- [`auto_decisions.md`](auto_decisions.md), [`connect.md`](connect.md) — context & setup.
- Per-folder `CLAUDE.md` files — layer-specific guidance.
