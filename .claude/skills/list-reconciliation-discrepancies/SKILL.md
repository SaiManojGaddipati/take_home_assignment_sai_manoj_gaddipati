---
name: list-reconciliation-discrepancies
description: >
  Lists every data-reconciliation discrepancy and data caveat in the mx (Moxie
  Medspa) dbt project — where the two transactional sources disagree, why raw
  revenue is not real revenue, the synthetic-uniformity and time-horizon gaps,
  and how the model handles each. Use when the user asks "what are the data
  issues / reconciliation problems / caveats", before defining or trusting a
  metric, or to brief someone on why the model is built the way it is. Reads the
  root CLAUDE.md (the source of truth) and can re-verify the numbers against the
  raw CSVs.
---

## Purpose

Produce a complete, well-organized list of the project's data-reconciliation
discrepancies and the design decisions that address them — accurate enough to defend
in an interview and clear enough for a non-engineer.

## Source of truth

The canonical list lives in the **root `CLAUDE.md`** under
"⚠️ Reconciliation discrepancies & data caveats". `implementation_plan.md` §0 has the
longer narrative. Always read the root `CLAUDE.md` first so the list stays in sync.

## Steps

1. **Read** `CLAUDE.md` (root). Extract the reconciliation section.
2. **Present** the discrepancies grouped by theme (below), and for each give: *what the
   discrepancy is → why it matters → how the model handles it*.
3. **Offer to re-verify** the headline numbers. If the user says yes, re-derive them from
   the raw CSVs in `full_files/` (preferred — fast and offline) with a small Python pass
   over `appointments.csv` / `medspas.csv`, or query the built marts via
   `.venv/bin/dbt`. Report any drift from the documented figures.

## The discrepancies (themes to cover)

1. **Two sources, two populations — they do not reconcile.** Appointment revenue ≠ the
   medspa table's `NET_REVENUE_P12M`. Completed-appt net (~$37.7M) is ~3% of the medspa
   table's summed P12M (~$1.32B). → Acquisition/spend metrics from the medspa table;
   behavioral metrics from appointments. Never sum appointments to get medspa revenue.
2. **Raw revenue on non-completed appointments is not real revenue.** Cancelled / No Show /
   Scheduled / Confirmed all carry full revenue. → Revenue & AOV use completed only.
3. **Synthetic uniformity.** Status is ~20% across all five values (Completed 79,681 of
   400,200) and uniform across medspas → completion rate carries no signal and is excluded
   from recommendations.
4. **Time-horizon gap.** Appt dates run to `asof_date` = 2029-02-11, but completed activity
   ends 2028-04-21. A trailing-12m window at the horizon would be near-empty → visits/yr
   uses `observation_years` (~4.3 yr completed span); `asof_date` is used only for cohort maturity.
5. **Acquisition-anchored retention.** All 193,766 clients have exactly one appt-#1 row, so
   anchoring on `client_appointment_number = 1` loses no one.
6. **Channel = acquisition channel.** Populated only on appt-#1 (`client_status='new'`); blank later.
7. **AOV uses gross** (tracks benchmark averages; net does not). Net-per-appt is a separate, unbenchmarked margin signal.
8. **Direction tension.** Marketing Spend % `higher_is_better = TRUE` (ascending thresholds)
   vs CAC/CPL `FALSE` (descending). The `performance_band` macro handles direction.
9. **Uneven benchmark tier coverage.** Only AOV & 180-Day Retention have tier rows; the other
   six have a single `'All'` row. Join: `metric_name AND benchmark_tier in (medspa_tier, 'All')`.
10. **Source typo fixed:** `medspsa_tier` → `medspa_tier` in staging.
11. **Expected null metric values.** 3 medspas have null `metric_value` (no completed activity
    / no mature cohort) → the one `severity: warn` in an otherwise green build.

## Output

A numbered/grouped list as above. Lead with the big one (#1, the two-population revenue
mismatch). If you re-verified numbers, show the figures and confirm they match (or flag drift).
Keep it skimmable; expand any single item on request.
