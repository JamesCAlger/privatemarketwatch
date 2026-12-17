# Slice 7: one-fund build

`scripts/one_fund_build.py --cik <10 digits> --work <empty folder>` builds the project for one fund (load, seed, run, test; not
`dbt build`). `scripts/compare_builds.py <left> <right> [--cik C]` lists the rows that differ per model table. Reference for the
table below: `target/slice7_before.duckdb`, a copy of `target/warehouse.duckdb` (full five-fund build, 2026-12-17 16:16, models
unchanged since 80271fe4). One-fund databases: `target/scratch/<fund>_base/scratch.duckdb` (git-ignored).

## Timing and tests (seconds)

Seconds vary with other work on the machine (compare runs overlapped some builds).

| Fund | load | seed | run | test | tests failing (of 2412 nodes incl. 5-fund pins) |
|---|---|---|---|---|---|
| Apollo 0001837532 | 1.0 | 26.3 | 176.3 | 169.3 | 130 errors, 5 warn |
| Ares 0001287750 | 0.9 | 26.6 | 301.9 | 199.0 | 128 errors, 5 warn |
| BCRED 0001803498 | 1.1 | 28.2 | 392.8 | 198.4 | 132 errors, 6 warn |
| Blue Owl 0001812554 | 1.1 | 32.2 | 236.2 | 196.7 | 139 errors, 7 warn |
| HPS 0001838126 | 1.1 | 33.5 | 170.6 | 183.7 | 144 errors, 5 warn |

Failing tests are expected (five-fund pins). They are compared with the fund's baseline, never read alone. `data/filed` file counts
before and after each build were equal (Apollo 198, Ares 231, BCRED 187, Blue Owl 165, HPS 165).

## Same inputs, same result

Apollo built twice (`apollo_base`, `apollo_rerun`): 306 tables compared, 0 differ. A one-fund build is reproducible. What differs from
the full build comes from the fund set, not from run-to-run noise.

## Differences from the full build, per fund

Ledger finding ids: identical for all five funds (ledger_finding, ledger_state, ledger_queue: same id set per fund). Attributes of the
fund's findings (ledger_finding_attribute): identical for all five (the left-only rows belong to the other four funds' findings).
int_observation_field: identical for all five.

| Fund | Models that differ | Cause |
|---|---|---|
| all five | dim_adviser, dim_entity, int_text_check_shape_legs, int_text_name_proposal_break/case/fit/page, ledger_finding_attribute | A |
| Apollo, Blue Owl, HPS | dim_date, fact_fund_period (2 rows), int_text_base_rate_window | B |
| BCRED, HPS | int_text_base_rate_window (2026-09-30 window) | B |
| Apollo, BCRED | int_correction_not_applied_finding, ledger_finding, ledger_state, ledger_queue (summary text only) | C |
| Apollo, Blue Owl, HPS | int_concept_set_changed_finding (example text only) | C |
| Apollo | int_text_proposal_verdict (2 rows, order inside checks_contradicting_small) | C |
| Ares | none beyond A | |

Causes, each shown by query:

- A, models that read across funds (a one-fund build holds a subset): dim_adviser (the build holds only the fund's adviser),
  dim_entity (same entity ids; first_seen, last_seen, alias_count narrow to the fund; 0 differing entities widen, 0 only in the one-fund
  build), int_text_check_shape_legs (every differing row is a shape_key absent from the one-fund build; 0 right-only rows),
  int_text_name_proposal_* (every differing unit belongs to a rule of another fund, by int_text_name_proposal_rule.cik),
  ledger_finding_attribute (0 right-only; left-only rows belong to the other four funds' findings).
- B, report dates are the union over funds: dim_date reads `stg_holdings` distinct report dates; `fact_fund_period` keeps financials only
  for dates in dim_date, so the 2022-09-30 and 2022-12-31 rows (has_positions false, net assets only) of Apollo, Blue Owl and HPS
  disappear when no other fund holds positions on those dates (held by Ares and BCRED). int_text_base_rate_window builds one window per
  date of int_text_rate_proposed_position (all funds): the left-only dates are held only by other funds (0 of the fund's own dates).
  A published value differs here: two fact_fund_period rows per fund.
- C, tie and order choices inside a model, which depend on the row order the fund set gives:
  - `max_by(example, report_date|accession|context_id)` in macro check_draft_finding where several detail rows share the key (Apollo: the two findings that differ have 3 and 2 tied rows,
    each with as many distinct example texts). The finding id and `seen` are equal; only `example` (and so
    `summary` in the ledger) names another correction.
  - int_concept_set_changed_detail: one row per concept with a null accession and context, so every row ties on the key; `example` names
    another concept. Equal: finding id, positions, fair value, concepts_added, concepts_removed.
  - int_text_proposal_verdict line `string_agg(distinct rv.contradicting_small, ',')` has no order; same items, other order.

## Models that read across funds

dim_date, dim_entity, dim_adviser, fact_fund_period (through dim_date), int_text_base_rate_window, int_text_check_shape_legs,
int_text_name_proposal_break/case/fit/page, ledger_finding_attribute (as a table that holds every fund's findings). Models with tie or
order choices that vary with the fund set: check_draft_finding macro (all `_finding` models built from it),
int_concept_set_changed_detail, int_text_proposal_verdict.

A gate that compares two one-fund builds is sound: they are reproducible. A gate that compares a one-fund build with the full build must
ignore group A and B models and the `example`, `summary` and list-order columns of group C.

## Stale tables in the reference database

`target/slice7_before.duckdb` holds 14 tables that no model or seed of the project builds (checked against the manifest of the one-fund
runs). They are left over from earlier builds of models that were renamed or removed, and a build into a new database does not create
them, so `compare_builds.py` reports them as "missing on the right". They are not differences in the current code.

int_concept_set_changed_finding_draft, int_equity_shares_finding_draft, int_foreign_unit_finding_draft, int_negative_value_finding_draft,
int_page_tag_differs_finding_draft, int_past_maturity_accruing_finding_draft, int_rate_bound_finding_draft, int_rate_legs_finding_draft,
int_value_ratio_finding_draft, int_text_check_base_cluster, int_text_check_base_cluster_group, int_text_check_spread_base,
int_text_check_spread_base_unit, int_text_class_position.

## How far a one-fund build may be compared

A one-fund build may be compared only with another build of the same fund. Against the full build it differs for the reasons above
(groups A, B and C). The only repeatability check run is the Apollo double build (306 tables, 0 differ); the other four funds were built once.

## Re-run after Part 1 (2026-12-17, Task 7)

Apollo built again with the Part 1 code (`apollo_new`: load 0.5 s, seed 33.2 s, run 175.7 s, test 193.3 s; 130 test errors and 5 warnings,
the same counts as `apollo_base`). `data/filed` kept 198 files; the junction was removed.

- Against `apollo_base` (the main test): the differences are the declared ones only. Correction ids changed on 1 correction that was re-keyed
  (`int_correction_target`, `_application`, `_screen`: `correction_id`, `key_resolution`; `int_observation_field`: 2 rows, `correction_id`;
  `int_industry_corrected` 1, `cmp_industry` 6, `int_correction_industry` 1). Four seed rows are the 28 `correction_field` rows that gained
  `|warehouse`; `expected_value` is a new column in four tables (shared columns equal). 0 differing observation values outside correction ids;
  published values (`wh_fact_observation`, `fact_observation`, `fact_fund_period`) identical; finding ids identical (101, all open).
- Against the new full build (`compare_builds --cik 0001837532`): only dim_adviser, dim_date, dim_entity, fact_fund_period,
  int_text_base_rate_window, int_text_check_shape_legs, int_text_name_proposal_break/case/fit/page, ledger_finding_attribute (groups A and B),
  and int_concept_set_changed_finding, int_correction_not_applied_finding, int_text_proposal_verdict, ledger_finding, ledger_state, ledger_queue
  (group C, text and order). Nothing else differs; the 14 stale tables show as missing as before.
