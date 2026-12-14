# Slice 6: the S6 checks enter the ledger; the rest of S5; S10

Built 2026-12-15 on `warehouse-slice-6`, not committed. Plan: `docs/2026-12-11-slice-6-plan.md` (S5, S10, "Checkpoint 2, the S6
checks", "Scope reset"). No new check was started.

Basis for every count: `target/warehouse.duckdb` after the selective build below. Queries: `scripts/slice6/q_s7pre_*.sql`, run
read-only from `warehouse/` with `scripts/slice5/run_sql_db.py`. Fair value is a sort key, not a measure of error. No page was read by a
person. A finding closed, or no finding at all, does not show a value is right.

## 1. What was built

| File | What changed |
|---|---|
| `models/intermediate/findings/int_<check>_finding.sql` (9) | Renamed from `int_<check>_finding_draft`; header states `seen` and kind |
| `int_rate_bound_detail.sql`, `dbt_project.yml` | New var `check_spread_max: 15` for the spread; all-in, cash, PIK stay 0 to 40 |
| `int_value_ratio_detail.sql` | X06 split by the unfunded footnote status (column `unfunded_status`) |
| `int_unresolved_row_detail.sql`, `int_unresolved_row_finding.sql` | New: rows with no decided role |
| `int_correction_not_applied_detail.sql`, `int_correction_not_applied_finding.sql` | New: corrections deferred, failed, rejected |
| `int_status_tag_only_detail.sql`, `int_status_tag_only_finding.sql` | New: slice F tag-only status rows |
| `seeds/check_group.csv` | Spread bound text; X06 now two groups; 19 new groups for the three new sources |
| `macros/check_draft.sql` | Three new entries; header. Macro names keep "draft" so nothing else had to be renamed |
| `macros/ledger.sql` | Twelve new entries in `ledger_finding_sources`, all with `size` |
| `_check_findings.yml` | Renamed entries, new entries, `outside_readers`, seven new unit tests, rate-bound test changed |
| `tests/check_draft_findings_cover_detail.sql` | Refs `_finding` (it covers the three new sources through the macro list) |
| `pytests/test_text_models_no_production.py` | New list of the S5/S10 models; one new test; the "held out of the ledger" test now checks they are in it |
| `ci/run_fixture_build.py` | Step (d) compares the ids of the twelve models across two builds |
| `tests/ci_fixture_expected_ledger.sql` | Ten fixture findings added as `open` |
| `ledger/README.md` | One row in the `seen` table |
| `docs/MODEL_MAP.md` | Regenerated (273 models) |

Not changed: any warning test or ceiling (`baseline_int_source_row_unresolved` included), any pin, the signatures seed, wrappers,
decisions, production marts, `data/`, `pipeline/`.

## 2. What entered the ledger

One finding id is `md5(check | cik | keys)`, first 16 hex characters (macro `check_draft_finding`). Size (`positions`,
`latest_report_date`, `fair_value_latest`, `fair_value_all`) is in `ledger_finding_size` for all twelve; never in `seen` or the id.

| Source | One finding is | `seen` | Kind |
|---|---|---|---|
| `int_rate_bound_finding` | fund, field | group, version | disposable_citation |
| `int_page_tag_differs_finding` | fund, field, basis | group, version | fix_only |
| `int_concept_set_changed_finding` | fund, report date | prior date, concepts added, concepts removed | disposable |
| `int_rate_legs_finding` | fund | group, version | fix_only |
| `int_negative_value_finding` | fund, group | group, version | sign groups disposable_citation; principal groups fix_only |
| `int_value_ratio_finding` | fund, group | group, version | fair value over cost disposable_citation; X06 see section 3 |
| `int_foreign_unit_finding` | fund, field | group, version | fix_only |
| `int_equity_shares_finding` | fund, report date | group, version | disposable |
| `int_past_maturity_accruing_finding` | fund | group, version | disposable_citation |
| `int_unresolved_row_finding` | fund, role reader's reason | group, version | fix_only |
| `int_correction_not_applied_finding` | fund, store, outcome, reason | count and md5 of the sorted correction ids | fix_only |
| `int_status_tag_only_finding` | fund, status | group, version, md5 of the rows | disposable_citation |

Choices on `seen`:

- Seven checks: group and version only. A disposition holds while the condition and thresholds are unchanged.
- Concept set changed: the change itself. The fund and date are in the id. It reopens when the concepts added or removed change.
- Equity share count: group and version. The fund and date are in the id. The S6 note proposed the counts; the brief says not the
  row count, so I left them out. A re-filing that moves the counts keeps a disposition.
- Corrections not applied: the plan asks for the corrections' ids. I store their count and the md5 of the sorted list. It reopens on
  any change of the set, as asked. One finding holds 842 corrections, so the list itself would make `seen` about 14 KB. The ids are
  in the detail model. **Deviation in form, not in effect.**
- Tag-only status: the finding is about specific positions, so the md5 of its rows is in `seen`. A ruling on 8 rows does not cover a
  9th.
- Versions stay 1. The rate-bound and X06 conditions changed in this task, but neither was ever in the ledger.

### Findings and rows per source and fund (`q_s7pre_groups.sql`, `q_s7pre_new_findings.sql`)

Rows are `positions` of the finding (distinct positions; for a correction, distinct targets; for the two fund-level checks, the
positions their detail sizes). Fair value in USD m. "On latest" = findings with a row on the fund's own latest report date, and their
fair value there.

| Source | Ares | BCRED | Blue Owl | Apollo | HPS | All: findings / rows | On latest: findings / FV | FV all dates |
|---|---|---|---|---|---|---|---|---|
| rate_bound | - | - | - | 1 / 1 | - | 1 / 1 | 0 / 0 | 5.6 |
| page_tag_differs | - | - | 1 / 2 | 2 / 5 | - | 3 / 7 | 1 / 85.4 | 394.6 |
| concept_set_changed | 2 / 2,732 | 2 / 2,270 | 2 / 1,578 | 5 / 3,150 | 5 / 2,355 | 16 / 12,085 | 1 / 26,035.7 | 407,233.9 |
| rate_legs | - | - | - | - | - | 0 | 0 | 0 |
| negative_value | 2 / 2 | - | 1 / 19 | 1 / 31 | 2 / 160 | 6 / 212 | 2 / 1.8 | 2,242.7 |
| value_ratio | 3 / 55 | 3 / 11 | 2 / 16 | 3 / 16 | 3 / 281 | 14 / 379 | 6 / 30.5 | 1,769.5 |
| foreign_unit | - | - | - | - | - | 0 | 0 | 0 |
| equity_shares | - | 5 / 226 | 3 / 91 | - | 4 / 24 | 12 / 341 | 2 / 1,510.7 | 5,087.8 |
| past_maturity_accruing | 1 / 26 | 1 / 1 | - | - | - | 2 / 27 | 0 / 0 | 208.8 |
| unresolved_row | 1 / 188 | 2 / 2 | 3 / 116 | 1 / 1 | - | 7 / 307 | 3 / 8,611.3 | 18,218.3 |
| correction_not_applied | 3 / 11 | 2 / 350 | 4 / 53 | 4 / 159 | 3 / 133 | 16 / 706 | 1 / 393.9 | 11,833.3 |
| status_tag_only | 3 / 29 | 3 / 100 | 3 / 11 | 3 / 87 | 3 / 13 | 15 / 240 | 4 / 435.5 | 13,423.4 |
| **All** | | | | | | **95** | | |

Rate legs and foreign unit hold no row today. They are in the ledger so that a row that fits them becomes a finding.

### Unresolved rows (`q_s7pre_unresolved_rows.sql`)

The warning test counts 315 contexts the role reader leaves unresolved. 8 of them a correction made a position (Ares 2, Apollo 6):
their role is decided, so they are not in the finding. **307 rows** in the finding.

| Reason id | From `int_source_row` | Rows |
|---|---|---|
| `no_term_fact` | rule 9, no term fact, not released | Ares 188, Blue Owl 72, BCRED 1, Apollo 1 |
| `aggregate_label_with_term_fact` | rules 4, 5 | Blue Owl 39 |
| `fair_value_facts_disagree` | rules 0 to 3 | Blue Owl 5 |
| `scope_no_term_fact` | rule 7 | BCRED 1 |
| `subtotal_with_term_fact`, `two_scopes`, `position_rules_conflict` | rule 6; rule 7; cross-check | 0 (kept for future rows) |

The reason id is built from the reader's own columns (rule, two-scope flag), not from its reason text, which holds counts. Fair value
is the context's filed number (`int_context_feature`), not normalised: an aggregate row's is a sum, a negative total stays negative.

### Corrections not applied (`q_s7pre_corrections.sql`)

Deferred 1,352 target rows (1,351 corrections), failed 7, rejected 3: the S0 baseline, all in the detail. 16 findings:

| Fund | Store, outcome, reason | Corrections |
|---|---|---|
| Ares | agent_investigate_rules deferred field_not_held; row_corrections deferred field_not_held; row_corrections_by_context rejected target_not_position | 104; 3; 2 |
| BCRED | row_corrections_by_context deferred field_not_held; deferred no_companion_column | 842; 2 |
| Blue Owl | row_corrections deferred field_not_held; failed rate_reading_unresolved; rejected bridge_ambiguous; row_corrections_by_context deferred no_companion_column | 1; 7; 1; 44 |
| Apollo | row_corrections deferred field_not_held; deferred no_companion_column; row_corrections_by_context the same two | 39; 106; 74; 3 |
| HPS | row_corrections deferred field_not_held; row_corrections_by_context deferred field_not_held; deferred no_companion_column | 3; 83; 47 |

Size: the warehouse's own final fair value of each targeted published position, counted once per finding. A target that is not a
published position adds nothing (BCRED: 842 deferred corrections, 40 on a published position).

The finding reads `int_correction_application` (ids, store, outcome, reason, target keys, field) and `int_observation`. It reaches
production's holdings only through the accepted key bridge `int_correction_target`, as `int_observation_field` does. The pytest checks
this (`test_s5_s10_finding_models_read_no_production`).

### Slice F tag-only status rows (S10)

240 rows, all in the detail: non-qualifying 63, unfunded 137, restricted 32, non-accrual 8 (BCRED 4, Ares 2, HPS 2). One finding per
fund and status: 15. The two large BCRED rows of the slice F review are in the BCRED non-accrual finding (fair value latest 458.4).

## 3. X06 split (`q_s7pre_x06_split.sql`)

Measured before the split was built (and the same after). The footnote status is `int_position_status`, status code `unfunded`.

| Fund | Rows with the status (disposable) | Rows without (fix_only) |
|---|---|---|
| HPS | 272 | 8 |
| Ares | 1 | 22 |
| BCRED | 1 | 9 |
| Apollo | 2 | 6 |
| Blue Owl | 0 | 5 |
| **All** | **276** | **50** |

326 rows, as in the brief. Every row stays in `int_value_ratio_detail` and in a finding. The status is unchecked: slice F reads it with
no check and does not publish it. It sorts rows and excuses none (model header, seed description, unit test
`int_value_ratio_detail_x06_split`: a row with the status goes to the first group, a row without it to the second, both in the
detail; the status alone raises nothing; the fair-value-over-cost group is not split).

Note: the one Ares row with the status is the SDLP subordinated certificates at 2022-09-30 (principal 269,806,000,000). It is a
likely scale error. It now sits in a disposable group; it is also in the two fix-only principal groups of the negative-value check.

## 4. Spread bound

`check_spread_max` is 15. One row is flagged, as expected: Apollo, 2024-12-31, spread 16.00 (set by a correction). All-in, cash and PIK
keep 0 to 40. Unit test: a spread of 16 is flagged; a spread of exactly 15 and an all-in rate of 16 are not.

## 5. H5 and H6 (`docs/slice_f_owner_review.md`)

Neither is built. Both are counts of rows in `int_position_status_check` (H5: 2 Apollo rows `not_tied` on non-accrual at cost; H6:
BCRED and HPS rows on the non-qualifying share). That model reads `stg_fund_financials`, production's fund financials file, for total
assets. A finding model may not read production's files, so neither can read it. H6 is also not a failure: its rows are
`other_denominator`, and the slice F review left it as a question on what the stated figure includes. A pytest toy case now shows the
detector catches a finding that reads the status check.

## 6. The ledger before and after (`q_s7pre_ledger_ids.sql`; before list `scripts/slice6/s7pre_ledger_ids_before.tsv`)

| Source | Before | After |
|---|---|---|
| `int_block_finding` | 83 | 83 |
| `int_text_rate_finding` | 62 | 62 |
| `int_text_class_finding` | 57 | 57 |
| `int_text_class_constraint_finding` | 53 | 53 |
| `int_text_name_finding` | 31 | 31 |
| `int_unresolved_value_finding` | 25 | 25 |
| `int_owner_rule_pending_finding` | 20 | 20 |
| `int_absent_rate_finding` | 18 | 18 |
| `int_page_total_row_finding` | 10 | 10 |
| `int_industry_finding` | 9 | 9 |
| `int_row_coverage_finding` | 7 | 7 |
| `int_name_corrected_finding` | 1 | 1 |
| `int_maturity_page_finding` | 0 | 0 |
| `int_concept_set_changed_finding` | - | 16 |
| `int_correction_not_applied_finding` | - | 16 |
| `int_status_tag_only_finding` | - | 15 |
| `int_value_ratio_finding` | - | 14 |
| `int_equity_shares_finding` | - | 12 |
| `int_unresolved_row_finding` | - | 7 |
| `int_negative_value_finding` | - | 6 |
| `int_page_tag_differs_finding` | - | 3 |
| `int_past_maturity_accruing_finding` | - | 2 |
| `int_rate_bound_finding` | - | 1 |
| `int_rate_legs_finding`, `int_foreign_unit_finding` | - | 0 |
| **All** | **376** | **468** |

**Id check: passed.** All 376 ids present before are present after (0 missing). The md5 of each older source's sorted id list is
identical before and after. 92 ids are new, all from the twelve new sources.

## 7. Runs

| Run | Result |
|---|---|
| `dbt parse` | ok |
| `dbt build --select check_group+ int_rate_bound_detail+ int_value_ratio_detail+ int_unresolved_row_detail+ int_correction_not_applied_detail+ int_status_tag_only_detail+ path:tests/ledger_finding_models_listed.sql --exclude-resource-type unit_test` | PASS=82 WARN=0 ERROR=0 SKIP=0 TOTAL=82 (the standing parse warning on the seed's `cik` column type) |
| Unit tests of the changed and new models (15 models) | PASS=16 WARN=0 ERROR=0 TOTAL=16 |
| `scripts/model_map.py`, then `--check` | 273 models, problems 0; current |
| `pytest pytests -q` | 758 passed (757 before; 1 new) |
| CI fixture build, first run | Failed as expected: `ci_fixture_expected_ledger` 10 rows, the new fixture findings. Build PASS=1981 WARN=6 ERROR=1 TOTAL=1988 |
| CI fixture build, after adding the 10 as `open` | exit 0, "fixture build passed". Build PASS=1982 WARN=6 ERROR=0 TOTAL=1988 (the six standing warnings); empty run PASS=2; unit tests and drift PASS=201; second build PASS=204. Ids identical across two builds for all 22 compared models. Of the twelve new ones, the fixture has rows for four (equity shares 1, unresolved rows 3, corrections not applied 5, tag-only status 1); the other eight compare two empty lists, so for them the check proves nothing yet |

## 8. Observations (gaps noticed, not built)

- The Ares SDLP row (likely principal scale error) carries the unfunded status, so X06 sorts it into the disposable group. It stays
  in two fix-only principal findings.
- HPS 272 X06 rows go to the disposable group on an unchecked status. A check of the unfunded status (slice F H10) would make the
  split trustworthy.
- `unresolved_row` Ares `no_term_fact`: 188 rows, filed fair value 5,306.7 m on Ares's latest date. Worth reading what these rows are.
- Blue Owl `rejected bridge_ambiguous`: the target has no context, so the finding has 0 rows and no size.
- H5 could become a finding if the non-accrual measures were computed in a model that does not read production's fund financials
  (they do not need total assets). A model change; not done.
- Old query files `scripts/slice6/q_s6_*.sql` name the `_finding_draft` models. The draft tables still sit in the local
  `target/warehouse.duckdb` (dbt does not drop them); they are stale. A full build on a fresh database will not have them.
- The macro file and names (`check_draft.sql`, `check_draft_sources`, `check_draft_finding`) still say "draft".
- Fixture: the correction findings include `rejected target_not_found` rows; the five funds have none today.

## 9. Deviations and stops

- Corrections not applied: `seen` holds the count and md5 of the sorted ids, not the ids themselves (section 2).
- Equity share count: `seen` without the counts the S6 note proposed (followed the brief).
- Unresolved rows: 307, not 315 (rows a correction made a position are left out; the warning test is unchanged).
- H5 and H6 not built (section 5).
- No existing test, ceiling, pin or count moved. Nothing stopped.

## 10. Not run, limits

- No full build. The selective build covered the changed models, their downstream and every ledger model. Upstream models were not
  rebuilt; nothing upstream changed.
- The warning tests were not re-run in this task (no upstream model changed).
- No page was read. The kinds are the seed's; a disposable group can close a real error if its condition is drawn too wide. The X06
  split rests on an unchecked status.
- Fair value orders the queue; it measures nothing about error. For unresolved rows it is the filed number.
- No comparison with production. No paid model call. Nothing committed.
