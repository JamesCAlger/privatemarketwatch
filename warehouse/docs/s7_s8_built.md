# Slice 6 S7 and S8: the warning tests, and size on every finding

Built 2026-12-15 on `warehouse-slice-6`, not committed. Plan: `docs/2026-12-11-slice-6-plan.md` (S7, S8, the owner rulings, the scope
reset). Spec: `docs/2026-12-11-slices-6-7-spec.md` 2.5 and 2.6. No new check was started.

Basis for every count: `target/warehouse.duckdb` and the data-test runs below. Queries: `scripts/slice6/q_s7_*.sql`, `q_s8_*.sql`, run
read-only from `warehouse/` with `scripts/slice5/run_sql_db.py`; the ceiling list from `scripts/slice6/s7_warning_ceilings.ps1` (a
DuckDB query over the manifest ran out of memory). A finding closed, or no finding at all, does not show a value is right. Fair value
orders the queue; it measures nothing about error.

## 1. The warning list at the start

`dbt test --exclude resource_type:unit_test` on the tables as built: **PASS=1999 WARN=152 ERROR=0 TOTAL=2151**. The 152 warning tests and
their counts: `docs/s7_warning_tests.csv`. S0 had 149; the three new ones are `baseline_int_correction_identifier_production_context` (2),
`baseline_int_filing_new_only` (3) and `baseline_int_field_normalised_unresolved_maturity_date_printed_date_out_of_range` (7, slice 6 S1).

For 150 of the 152 the count equals the ceiling compiled into the test (`error_if '>N'`). So every pin below is the recorded number; no
recorded number moved. The other two are the warn-only block rise guards (section 5).

## 2. Treatments (`docs/s7_test_treatment.csv`, one row per warning test)

| Treatment | Group | Tests | Rows at the start |
|---|---|---|---|
| pin | comparison with production | 62 | 48,710 |
| pin | bookkeeping (corrections, loader, rules applied, checks of proposed reads) | 35 | 5,886 |
| pin | bookkeeping on an intermediate reader, superseded | 24 | 9,247 |
| pin | page or layout parsing | 14 | 11,543 |
| pin | held for slice 9 (the five `one_*`) | 5 | 527 |
| covered (deleted) | reader coverage or value doubt | 8 | 399 |
| finding (deleted, now a ledger source) | reader coverage or value doubt | 2 | 43,722 |
| undecided, stopped | rise guard | 2 | 3 |
| **All** | | **152** | 120,037 |

Against S0's table: comparison 55 -> 62 (all cmp tests found warning, plus three that read production: the two filed-value tests the owner
put in this group, `int_correction_identifier_production_context`, `int_correction_target_production_bridge`, `int_field_*_sum_not_tied`
which read production's financials file, `fund_quarter_without_positions` which reads `fact_fund_period`). S0's 43 "findings" became 8
covered, 2 findings, 24 superseded pins and a few pins by group (below).

### How a pin works

- Macro `macros/pin.sql` `pin_config(n)`: `severity error`, `warn_if '!=n'`, `error_if '!=n'`, tags `baseline_ceiling` and `pinned`. dbt
  checks `error_if` first, so a pinned test never warns: it passes at its number and fails on any change, up or down.
- The number stays where it was recorded (`baseline_max`, `cmp_amount_max`, `cmp_amount_detail_max`, `cmp_rate_max`, `cmp_rate_detail_max`,
  `correction_outcome_max` and the other correction vars). Each pinned test's dated reason is in the new var `pin_reason` (140 lines).
- Applied once in the six generic macros (`baseline_cmp_cause`, `baseline_cmp_amount_cause`, `baseline_cmp_rate_cause`,
  `baseline_correction_count`, `baseline_corrected_amount_changed`, `baseline_normalised_unresolved`) and in 48 singular tests. Every
  instance of those six macros is pinned, so the 243 instances at 0 became `!=0` pins: the same test as their old `>0`, now tagged.
- After the task: 383 tests are pinned (140 that warned, 243 at 0); no test has a ceiling above zero.

### Pins whose cause is still open (the pin holds them; it settles nothing)

| Test | Count |
|---|---|
| `baseline_cmp_amount_published_principal_amount_owner_review` | 166 |
| `baseline_cmp_amount_published_principal_amount_usd_owner_review` | 166 |
| `baseline_cmp_amount_published_principal_amount_currency_owner_review` | 59 |
| `baseline_cmp_amount_published_shares_owner_review` | 48 |
| `baseline_cmp_amount_unpublished_principal_amount_owner_review` | 15 |
| `baseline_cmp_amount_unpublished_principal_amount_usd_owner_review` | 15 |
| `baseline_cmp_amount_unpublished_principal_amount_currency_owner_review` | 15 |
| `baseline_cmp_amount_unpublished_shares_owner_review` | 15 |
| `baseline_cmp_published_not_yet_explained` | 2 |
| `baseline_cmp_rate_published_interest_rate_owner_review` | 1 |
| `baseline_cmp_rate_published_interest_rate_cash_owner_review` | 1 |
| `baseline_cmp_rate_published_rate_kind_owner_review` | 1 |
| `baseline_cmp_rate_published_spread_owner_review_pik_correction_leaves_spread_unread` | 2 |
| `baseline_cmp_rate_published_maturity_date_nye_printed_maturity_production_empty` | 79 |
| `baseline_cmp_rate_unpublished_maturity_date_nye_printed_maturity_production_empty` | 2,384 |

Each says "OPEN" in its `pin_reason`; the pytest fails if one does not. All are comparisons with production (never ledger findings, owner
ruling after S0).

### Pins that S0 grouped as reader coverage or value doubt

| Test | Count | Why a pin |
|---|---|---|
| `filed_position_fact_no_row` | 896 | Filed facts on no table row. Every published position's fair-value fact is placed (`int_page_position_not_placed` 0). Page parsing |
| `int_aggregate_level_unknown` | 47 | Aggregate rows (one fund's cash bucket), not published positions. Layout parsing |
| `int_aggregate_fair_value_two_precisions` | 45 | Ruling R4 applied (the finer precision taken); aggregates |
| `int_repeated_commitment_value` | 24 | All 24 unpublished (JV schedule): no published value in doubt (`q_s7_misc.sql`) |
| `int_filing_refused` | 2 | BCRED 2022-06-30 and HPS 2022-12-31: no candidate filing with position facts; nothing published there (`q_s7_misc.sql`) |
| `int_field_read_cost_filer_concept` | 196 | A rule's applications (`concept_is_cost`); superseded reader |
| `fund_quarter_without_positions` | 6 | Reads `fact_fund_period`: comparison |
| `int_field_corrected_sum_not_tied`, `int_field_normalised_sum_not_tied` | 3, 11 | Read production's financials file (`stg_fund_financials`): comparison |
| `int_text_all_in_tag_is_leg` | 18 | Rows taken out of the checks of the proposed read; superseded by `int_rate_legs_detail` |

### Bookkeeping on an intermediate reader (owner ruling "a count must be taken at the final value")

Each names the model that supersedes it, in the table and in `pin_reason`:

| Tests | Reader | Superseded by |
|---|---|---|
| 13 `int_field_normalised_unresolved_*` | `int_field_normalised` | `int_observation_field`; unresolved values there are in `int_unresolved_value_finding` or `int_owner_rule_pending_finding` |
| `int_field_normalised_maturity_before_report_date` (73) | `int_field_normalised` | `int_observation_field`; the accruing ones are `int_past_maturity_accruing_finding` |
| 4 `int_field_read_unresolved_*`, `int_field_read_cost_filer_concept` | `int_field_read` | `int_field_normalised`, then `int_observation_field` |
| `int_source_row_unresolved` (315) | `int_source_row` | `int_row_corrected`; `int_unresolved_row_finding` holds 307 (the 8 left were made positions by a correction) |
| `int_text_rate_unread` (41 groups) | `int_text_rate_read_cell` | `int_unresolved_reason` |
| `int_text_leg_identity_fail` (10) | `int_text_check_leg_arithmetic` | `int_rate_legs_detail` (0 rows on the final values) |
| `int_text_code_no_rule_no_legend` (12 pairs) | `int_text_check_legend_code` | `int_text_rate_read` (and the new `int_reference_rate_unread_finding`) |
| `int_text_reference_rate_column_not_found` (2,272) | `int_text_reference_rate_read` | `int_text_rate_read`; absent rates of drawn loans are `int_absent_rate_group` |

The normalised unresolved tests are not covered: on the final value most of their rows have a value or are absent
(`q_s7_cov_normalised.sql`; text_not_read on interest_rate: 1,886 rows, 491 now have a value, 303 absent, 1,092 unresolved = 40 in the
unresolved-value finding + 1,052 in the pending-rule finding).

## 3. Tests deleted

| Test | Rows | Treatment | Finding source | Proof |
|---|---|---|---|---|
| `baseline_int_field_normalised_unresolved_maturity_date_printed_date_out_of_range` | 7 | covered | `int_unresolved_value_finding` | 7 of 7 in `int_unresolved_value_detail` on the final value (`q_s7_cov_normalised.sql`) |
| `baseline_int_field_normalised_unresolved_principal_amount_usd_no_fx_rate` | 1 | covered | `int_unresolved_value_finding` | 1 of 1 (reason `currency_tag_unconvertible`), same query |
| `baseline_int_label_head_cut_over_cut` | 6 | covered | `int_text_name_finding` | 6 of 6 in `int_text_name_held`, N9, reason over_cut (`q_s7_cov_other.sql`) |
| `baseline_int_text_rate_constraint_fail` | 306 | covered | `int_text_rate_finding` | 306 of 306 name a rule id, so all are rows of the finding (`q_s7_cov_other.sql`) |
| `baseline_int_text_rate_constraint_dropped` | 13 (9 positions) | covered | `int_text_rate_finding` | all 13 held on the same field with a rule id (`q_s7_cov_other.sql`, `q_s7_misc.sql`) |
| `baseline_int_page_total_row_context_not_aggregate` | 8 | covered | `int_page_total_row_finding` | 8 rows = printed_rows of the findings of that status (`q_s7_cov_other.sql`) |
| `baseline_int_page_total_row_context_unresolved` | 2 | covered | `int_page_total_row_finding` | 2 = printed_rows of that status |
| `baseline_label_split_no_fit` | 56 | covered | `int_label_unparsed_finding` (new) | 56 of 56 in `int_label_unparsed_detail`, reason no_fit (`q_s7_cov_after.sql`) |
| `baseline_int_label_unparsed` | 285 | finding | `int_label_unparsed_finding` | re-measured on the final value: all 285 published, issuer and instrument graded untested (`q_s7_label_unparsed_final.sql`) |
| `baseline_int_text_reference_rate_code_not_mapped` | 43,437 | finding (owner's rewrite) | `int_reference_rate_unread_finding` | at the final read 12 (one fund: "Equity plus" 5, "N" 4, "Variable" 2, "NIBOR" 1; `q_s7_refrate_final.sql`) |

Their ceilings are removed from `baseline_max` (each line replaced by a dated comment); var `s7_removed_tests` lists them. The two generic
instances are removed from `models/intermediate/read/_read.yml`; their pairs stay in `normalised_unresolved_declared` (the rows still exist
at the normalised stage), with a comment.

**Interpretation to check:** five of the covered tests are covered by ledger sources older than slice 6 (`int_text_name_finding`,
`int_text_rate_finding`, `int_page_total_row_finding`). The brief says "a ledger finding built in slice 6". I read it as "a finding in the
ledger now". If the owner meant slice 6 sources only, these five go back as pins (their files are in git).

## 4. The two new finding sources

Built with macro `check_draft_finding` (entries in `check_draft_sources`, seed `check_group`, `ledger_finding_sources` with size). seen:
group_id, group_version. Kind fix_only. Unit tests: `int_label_unparsed_detail_cases`, `int_reference_rate_unread_detail_cases` (rows that
fit and rows that must not).

| Source | One finding is | Findings | Positions | FV latest, USD m | FV all, USD m |
|---|---|---|---|---|---|
| `int_label_unparsed_finding` | fund, unparsed reason | 9 | 285 | 1,763.0 | 8,188.8 |
| `int_reference_rate_unread_finding` | fund | 1 | 12 | 62.9 | 437.3 |

The label detail keeps the test's condition; published is read from `int_observation` (same 285 rows). 175 of the 285 are also rows of
`int_text_name_finding` (N9): the same position can sit in two findings.

## 5. Undecided: stopped, left as they are (2)

| Test | Count | What it counts | Why stopped |
|---|---|---|---|
| `baseline_int_block_layout_not_described` | 1 row | funds whose layout findings exceed `block_layout_findings_max`: Blue Owl 2 against 1 | A rise above the recorded ceiling, already warning at S0 (2026-12-11); not tied to a slice 6 change |
| `baseline_int_block_no_membership` | 2 rows | funds whose no-membership blocks exceed `block_no_membership_max`: BCRED 20 against 19, Blue Owl 5 against 3 | Same |

Both are warn-only rise guards (`severity warn`). Their blocks are all in ledger layout findings of `int_block_finding`, but the counts
differ from what `dbt_project.yml` records with no cause I could tie to slice 6 (`q_s7_block_rise.sql`). Not pinned, not deleted, ceilings
not raised. They are the only warnings left.

## 6. Tests at a ceiling of zero

291 tests had `error_if '>0'` at the start: all `severity error`, all passing. After: 48 keep `'>0'`, 243 (instances of the six pinned
generic macros) are `'!=0'` pins; all error. None is a warning.

Not in that set and listed here: 26 warn-only tests (`severity warn`). 24 passed at the start and still do (the moved tests of the
name, class and industry comparisons and per-fund rise guards with the ceiling inside their SQL); the 2 above warn. They were not
changed (no new check; no change of severity). The pytest lists them by name.

## 7. Size on every finding (S8)

New model `int_finding_size_older` (finding_detail, `models/intermediate/findings/`): one row per finding of the ten older sources. It
reads those finding models and their row lists and changes none of them. `ledger_finding_size` now covers every source: entries with
`size` read the finding, entries with `size_model` read `int_finding_size_older`. Two new columns: `size_basis`, `size_null_reason`.

| Basis | Used for | Size |
|---|---|---|
| rows | text name, names after corrections, text class, class constraints, text rate, industry, maturity page, row coverage, and all slice 6 sources | final fair value (`int_observation`) of the finding's positions, latest date and all dates |
| gap | block not tied | absolute difference of the block; positions = published members |
| printed_total | total row on a non-aggregate context | the finding's printed fair value (one printed row per finding today) |
| largest_unchecked_total | layout not described | largest filed total among its blocks per date (blocks nest, so totals are not added within a date), summed over dates |

Coverage (`q_s8_size_coverage.sql`): **479 of 479 findings have exactly one size row; 0 have a null size.** The older sources: block 83
(74 gap, USD 4,712.6m latest; 9 layout, 132,996.2m), total row 10 (1,859.2m), text name 31 (13,974.2m), text class 57 (8,876.6m), class
constraint 53 (4,087.8m), text rate 62 (7,916.6m), industry 9 (1,046.8m), row coverage 7 (2,479.4m), names after corrections 1 (138.3m),
maturity page 0 findings. Largest by basis: `q_s8_top.sql`.

Tests: `tests/ledger_finding_size_one_per_finding.sql` (every ledger finding exactly one size row; a null size always has a reason; every
source declares size or size_model), `tests/int_finding_size_older_positions_match.sql` (the restated row lists give each older finding its
own position count). `ledger_finding_size`'s not_null tests now apply where there is a size (a null with a reason is allowed, as spec 2.6
asks; none today).

## 8. Ledger before and after (`q_s7_ledger_ids.sql`, `q_s7_ledger_md5.sql`)

| | Before | After |
|---|---|---|
| Findings | 469 | 479 |
| Ids before missing after | | 0 |
| New ids | | 10 (label unparsed 9, reference rate 1) |
| seen changed on a kept id | | 0 |
| md5 of the sorted 469 ids | 0269bdbbb6f2a5a39fa39ab068b3e767 | 0269bdbbb6f2a5a39fa39ab068b3e767 |

**Id check: passed.** The md5 of every source's sorted ids is the same before and after (before list `scripts/slice6/s7_ledger_ids_before.tsv`).

## 9. Runs

| Run | Result |
|---|---|
| Data tests before (`dbt test --exclude resource_type:unit_test`) | PASS=1999 WARN=152 ERROR=0 TOTAL=2151 |
| `dbt parse` | ok |
| `dbt build --select check_group+ int_label_unparsed_detail+ int_reference_rate_unread_detail+ int_finding_size_older+ path:models/ledger --exclude resource_type:unit_test` | PASS=103 WARN=0 ERROR=0 |
| Same for the two new details after a comment change | PASS=40 WARN=0 ERROR=0 |
| Unit tests of the findings and ledger folders | PASS=30 WARN=0 ERROR=0 |
| Data tests after | **PASS=2154 WARN=2 ERROR=0 TOTAL=2156** (the 2 stopped rise guards) |
| `scripts/model_map.py`, then `--check` | 281 models, problems 0; current |
| `pytest pytests -q` | 763 passed (758 before: 4 in `test_s7_test_treatment.py`, 1 size-model guard) |
| CI fixture build, first run | failed as expected: `ci_fixture_expected_ledger` 1 row (the fixture's new label-unparsed finding) |
| CI fixture build, after listing it as open | exit 0, "fixture build passed". Build PASS=2013 WARN=1 ERROR=0 TOTAL=2014; empty run PASS=2; unit tests and drift PASS=208; second build PASS=212; ids identical across two builds for all compared models (label unparsed 1 id; reference rate 0 rows) |

## 10. Observations (not built)

- The two block rise guards (section 5): BCRED and Blue Owl have more undescribed-layout blocks than recorded, since before slice 6.
- Pinning the six generic macros tags all their instances `baseline_ceiling`, so the fixture no longer runs the zero-valued
  `baseline_normalised_unresolved` instances (rule_conflict and the like) either. They still run on the real data.
- 175 positions are in both the label-unparsed finding and the N9 name finding.
- Comments in `int_text_name_worklist.sql`, `int_text_name_constraint.sql`, `int_text_rate_constraint.sql` and `_checks.yml` still name the
  deleted tests; they describe history and were not edited.
- The layout sizes are large (one undescribed JV layout: USD 62.3bn latest) because the unchecked total is a fund-level total. Size
  orders the queue only.
- The total-row size takes one printed row per finding; a finding with several rows would be undersized (none today).
- `s0_test_table.csv` called 43 tests findings; most were on intermediate readers. The owner's ruling turned them into superseded pins.

## 11. Deviations

- Five tests counted covered by ledger sources older than slice 6 (section 3).
- Ten tests S0 grouped as reader coverage or value doubt are pinned by group (section 2), each with its reason.
- `q_s7_warning_ceilings` is a PowerShell script (`scripts/slice6/s7_warning_ceilings.ps1`), not SQL: DuckDB ran out of memory on the manifest.
- `int_finding_size_older` is kind `finding_detail` (the findings folder admits finding and finding_detail only).
- Stopped on the two block rise guards.

## 12. Not run, limits

- No full `dbt build`. The selective build covered the new and changed models and every ledger model; the full data-test run covered every
  data test on the tables as built.
- No page was read. Coverage proofs compare our own rows.
- A pin holds a count still; it proves nothing about the rows behind it.
- No comparison with production beyond the existing cmp tests. No paid model call. Nothing committed.
