---
name: describe-project
description: >
  Produces an easy-to-digest description of the mx (Moxie Medspa Performance) dbt
  project by reading its CLAUDE.md files. Synthesizes what the project is, the data
  sources, the staging → intermediate → marts → semantic layers, the two marts plus
  semantic layer, the key reconciliation caveats, and how to run it — written to be
  readable for both an engineer/agent and a non-technical end user. Use when someone
  asks "what is this project / give me an overview / orient me", when onboarding, or
  when the dbt-modeler agent needs fast context.
---

## Purpose

Give a clear, skimmable orientation to the project that works for two audiences at once:
an engineer or agent who needs structural context, and an end user who needs the gist.

## Steps

1. **Read the CLAUDE.md files** (they are the context layer; don't reverse-engineer from SQL):
   - `CLAUDE.md` (root) — overview, run instructions, reconciliation caveats, conventions, build order.
   - `models/CLAUDE.md` — layer architecture and conventions.
   - `models/staging/medspa/CLAUDE.md`, `models/intermediate/medspa/CLAUDE.md`,
     `models/marts/core/CLAUDE.md`, `models/semantic/CLAUDE.md` — per-layer detail.
   - `macros/CLAUDE.md` — the two macros.
2. **Synthesize** — don't dump the files. Merge into the structure below, resolving overlap.
3. **Keep numbers accurate** — pull figures (row counts, the ~3% revenue mismatch, dates)
   straight from the root `CLAUDE.md`; don't invent.

## Output structure

Produce two tiers so each audience can stop where they need to:

**1. In one line** — what this project is (a dbt + Snowflake project turning three raw
medspa tables into two marts + a semantic layer for BI and AI-queryable benchmarking).

**2. The gist (for everyone)** — 4–6 plain-language bullets:
- What problem it solves / what it produces (`fct_medspa_performance` wide KPI fact;
  `metric_medspa_benchmark` long, AI-queryable benchmark table; MetricFlow semantic layer).
- The data: three raw tables (appointments, medspas, benchmarks), static synthetic data.
- The **one caveat everyone should know**: the appointment and medspa tables describe
  different populations and don't reconcile — so revenue/behavior come from different sources.
- How it's built: layered (staging → intermediate → marts → semantic), one `dbt build`.

**3. The structure (for engineers/agents)** — a compact map:
- Layers + materializations (staging = views, intermediate = ephemeral, marts = tables).
- The models in each layer and their grain (small table).
- Conventions (per-model YAML, dbt 1.11 test idiom, native + dbt_utils tests, disabled
  incremental scaffolds, surrogate-key style).
- How to run (`​.venv/bin/dbt …`, profile `mx`, the gitignored PAT in `profiles.yml`).
- Build order.
- Pointers: where the reconciliation caveats and metric logic live, and the related
  skills (`list-reconciliation-discrepancies`, `verify-metric-logic`).

Keep it tight and scannable (headers + bullets/tables). Favor clarity over completeness;
link onward to the CLAUDE.md files and the other skills for depth.
