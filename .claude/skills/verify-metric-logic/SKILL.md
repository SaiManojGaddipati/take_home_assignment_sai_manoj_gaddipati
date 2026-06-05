---
name: verify-metric-logic
description: >
  Verifies the definition logic of a metric/measure in the mx (Moxie Medspa) dbt
  project — traces its formula through the staging → intermediate → marts → semantic
  layers, checks it against the documented intent in the CLAUDE.md files and
  implementation_plan.md, checks the benchmark join and direction flag, and surfaces
  any data-reconciliation issues relevant to that metric. Use when the user wants to
  confirm a metric (AOV, CAC, CPL, return rate, retention, rebook rate, visits/yr,
  spend %, conversion, etc.) is computed correctly, before adding/changing a metric,
  or when a number looks off.
---

## Purpose

Confirm a metric is defined and computed the way it's supposed to be, and call out any
reconciliation caveat that affects how it should be read — so a reviewer or the
**dbt-modeler** agent can trust it (or fix it).

## Inputs

The metric to verify (e.g. `aov`, `cac`, `cpl`, `return_rate_12m`, `retention_rate_180d`,
`rebook_at_checkout_rate`, `avg_visits_per_year`, `marketing_spend_pct_revenue`,
`lead_to_customer_conversion`, `net_rev_per_appointment`). If not given, use
**AskUserQuestion** to pick one (offer the common metrics above).

## Steps

1. **Locate the definition.** `grep` the metric across `models/intermediate/medspa/`,
   `models/marts/core/`, and `models/semantic/`. Note the owning model + line, and whether
   it's also exposed in `sem_appointments.yml` or `metric_medspa_benchmark`.
2. **Extract the formula** as written (numerator/denominator, filters, joins, `nullif`,
   `case` logic). Read the owning model and the layer `CLAUDE.md`.
3. **Compare to intent** in the root `CLAUDE.md` reconciliation section and
   `implementation_plan.md` §0. Check specifically:
   - **Source population:** acquisition/spend metrics must read the **medspa table**;
     behavioral metrics must read **appointments** (and completed-only where revenue is involved).
   - **Completed-only filter** for revenue/AOV (`is_completed` / `int_appointments__completed`).
   - **AOV = gross / completed count**; net-per-appt is separate and unbenchmarked.
   - **Visits/yr divides by `observation_years`**, not a trailing window.
   - **Cohort metrics** (return/retention) are acquisition-anchored and restricted to mature
     cohorts (`is_mature_180/365`).
   - **Benchmark join + direction:** `metric_name AND benchmark_tier in (medspa_tier, 'All')`;
     `higher_is_better` correct (FALSE for CAC/CPL); banding via the `performance_band` macro.
   - **Tests** in the model `.yml` match the metric's real range (rates [0,1]; costs/AOV ≥ 0).
4. **Optionally re-compute** to confirm: run a targeted query via `.venv/bin/dbt` (e.g.
   `dbt show` / a `compile`d snippet) or re-derive from `full_files/` CSVs, and compare to
   the built `metric_medspa_benchmark` / `fct_medspa_performance` value.
5. **Surface relevant reconciliation issues.** Only the ones that actually bear on this
   metric — e.g. for AOV: gross-vs-net and completed-only; for CAC/CPL: medspa-table source
   (not appointments) and the descending-threshold direction; for visits/yr: the time-horizon
   gap; for completion rate: synthetic uniformity → no signal. (Pull from the
   **list-reconciliation-discrepancies** skill if you need the full set.)

## Output

Report:
- **Metric** + where defined (`file:line`).
- **Formula as written** (one line).
- **Intended definition** (from the docs).
- **Verdict:** ✅ consistent / ⚠️ consistent but watch-out / ❌ inconsistent — with the specific reason.
- **Relevant reconciliation notes** (bullet list, only the applicable ones).
- If re-computed: the value(s) and whether they match.
- If ❌ or ⚠️: a concrete suggested fix (and offer to hand it to the dbt-modeler agent).
