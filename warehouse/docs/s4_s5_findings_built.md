# Slice 6 S4 and S5: reasons, and the findings for unresolved values, pending owner rules and absent rates

Built 2026-12-14 on `warehouse-slice-6`, not committed. Plan: `docs/2026-12-11-slice-6-plan.md` (S4, S5, S8, S10a and the owner
rulings). Spec: `docs/2026-12-11-slices-6-7-spec.md` 2.3 to 2.9. Design: `docs/s4_reasons_design.md` Parts B and C, as changed by
`docs/s4a_spread_rule_built.md`.

Basis for every count: `target/warehouse.duckdb` after the selective build below (2026-12-14). Queries: `scripts/slice6/q_s5_*.sql`,
run read-only from `warehouse/` with `scripts/slice5/run_sql_db.py`. "Latest" is each fund's own latest report date with a published
position. Fair value is a sort key, not a measure of error. No page was read by a person: a "fact" is what our own readers hold.

A finding closed is not a value proven right. The reason list was written against today's rows, so a small `unexplained` count is
partly by construction. It is the starting point, not a result.

## 1. What was built

| File | Kind | What it is |
|---|---|---|
| `models/intermediate/checks/int_reason_fact.sql` | check | The facts, one row per published position (design note B.2) |
| `models/intermediate/checks/int_unresolved_reason.sql` | check | One reason for every unresolved value |
| `models/intermediate/checks/int_absent_rate_group.sql` | check | One group for every absent all-in rate or spread on a drawn loan |
| `models/intermediate/findings/int_unresolved_value_detail.sql`, `int_unresolved_value_finding.sql` | finding_detail, finding | Unresolved values: one finding per fund, field, reason |
| `models/intermediate/findings/int_owner_rule_pending_detail.sql`, `int_owner_rule_pending_finding.sql` | finding_detail, finding | Unsigned class rules: one finding per fund and rule key |
| `models/intermediate/findings/int_absent_rate_detail.sql`, `int_absent_rate_finding.sql` | finding_detail, finding | Absent rates on drawn loans: one finding per fund, field, group |
| `models/ledger/ledger_finding_size.sql` | ledger | Size of the new findings: positions, latest report date, `fair_value_latest`, `fair_value_all` |
| `seeds/unresolved_reason.csv` | seed | The reason list: id, field scope, rank, kind, version, in_ledger, ledger_note, description |
| `seeds/absent_rate_group.csv` | seed | The absent-rate groups, same columns plus field |
| `models/intermediate/checks/_reasons.yml`, `findings/_reason_findings.yml` | yml | Entries, column tests, three unit tests |
| `tests/int_unresolved_reason_one_per_value.sql` | test | Every unresolved value has exactly one reason, and no other value has one |
| `tests/int_unresolved_value_finding_covers_detail.sql`, `int_owner_rule_pending_finding_covers_detail.sql`, `int_absent_rate_finding_covers_detail.sql` | test | Every detail row is in exactly one finding; each finding counts its detail; no pending finding names a signed key; every absent rate is in one group |
| `tests/int_unresolved_reason_owner_rule_carried.sql` | test | Every `owner_rule_pending` value is in the pending-rule detail, and no value is in both finding models |
| `tests/s5_reason_models_one_row.sql` | test | One fact row per published position; detail grain |
| `pytests/test_s5_reasons.py` | pytest | Every seed reason has exactly one condition line in the model; ranks unique; `unexplained` last; the group CASE follows the seed's rank |
| `scripts/slice6/q_s5_*.sql`, `s5_ledger_ids_before.tsv` | queries | The measurements below; the ledger's ids before the build |

Changed:

- `macros/ledger.sql`: three entries in `ledger_finding_sources`, and an optional entry key `size` (documented in the macro header).
  The ten existing entries are unchanged.
- `pytests/test_text_models_no_production.py`: `int_owner_rule_pending_detail` added to the allowed readers of the class candidate
  models (see section 6); a new test that the ten new models reach no production view, mart or comparison model.
- `tests/ci_fixture_expected_ledger.sql`: the 25 new fixture findings, all `open`.
- `ci/run_fixture_build.py`: step (d) compares the ids of the three new finding models across two builds.
- `seeds/_seeds.yml`, `models/ledger/_ledger.yml`: entries. `docs/MODEL_MAP.md`: regenerated (247 models, 0 problems).

Not changed: the ten existing finding models, `ledger_finding`, `ledger_state`, `class_value_rule_signed.csv`, wrappers, decisions,
production marts, anything outside `warehouse/`.

## 2. The reason list as built (`q_s5_reason_totals.sql`, `q_s5_reasons.sql`)

A value takes the lowest-ranked reason whose condition holds and whose field scope holds its field. The reader's own reasons pass
through (ranks 1 to 6, and 33 to 35 for the spread rule's reasons); ranks 10 to 80 split the reader's `text_not_read` and hold only
on a value with that reason. Values count `interest_rate_kind`, `industry_filled` and `principal_fx_rate` beside their sibling field.

| Rank | Id | Kind | In ledger | Condition, in words | Values | Positions | Latest positions | Latest FV, USD m |
|---|---|---|---|---|---|---|---|---|
| 1 | `values_differ` | disposable_citation | yes | reader reason: tag and printed number (or two tags) disagree | 3 | 1 | 0 | 0 |
| 2 | `pik_printed_not_tagged` | fix_only | yes | reader reason: a PIK part printed, not tagged | 3 | 3 | 0 | 0 |
| 3 | `currency_tag_unconvertible` | fix_only | yes | reader reason `no_fx_rate`: the principal's currency tag has no rate (the KPW row) | 2 | 1 | 0 | 0 |
| 4 | `printed_date_out_of_range` | disposable_citation | yes | reader reason: printed maturity outside 1950 to 2098 | 7 | 7 | 1 | 3.5 |
| 5 | `unresolved_marker` | fix_only | yes | reader reason: a footnote marker resolves to none or several | 1 | 1 | 0 | 0 |
| 6 | `no_heading_at_level` | fix_only | yes | reader status: no industry heading where the rule looks | 60 | 30 | 2 | 491.1 |
| 10 | `owner_rule_pending` | owner | no (carried by the pending-rule finding) | an unsigned class rule would set this rate, cash leg or kind | 3,183 | 1,061 | 73 | 2,596.3 |
| 20 | `pik_only_no_margin` | disposable | yes | spread on a PIK-only row, coupon reading, no printed reference rate | 0 | 0 | 0 | 0 |
| 33 | `pik_above_printed_total` | disposable_citation | yes | spread rule's reason: PIK above the printed total | 4 | 4 | 0 | 0 |
| 34 | `printed_total_differs` | fix_only | yes | spread rule's reason: printed total is neither T nor T + P | 0 | 0 | 0 | 0 |
| 35 | `printed_total_not_read` | fix_only | yes | spread rule's reason: printed total not read | 341 | 341 | 23 | 1,304.6 |
| 40 | `printed_number_no_rule` | fix_only | yes | a number in the row's rate cells has no reading rule | 12 | 3 | 0 | 0 |
| 50 | `margin_reading_no_all_in` | disposable | no (slice 8) | R2b set the spread and the read holds no all-in rate | 909 | 303 | 26 | 578.4 |
| 60 | `read_input_unused` | fix_only | yes | the read holds an all-in rate (rate fields), a margin (spread), or a reference rate with a PIK margin | 52 | 13 | 0 | 0 |
| 70 | `nothing_printed_in_rate_column` | disposable | yes | placed; ruled rate column; the row's cells blank or N/A | 0 | 0 | 0 | 0 |
| 71 | `no_rate_column` | disposable | yes | placed; a headed table with no ruled rate column and no rate header | 0 | 0 | 0 | 0 |
| 72 | `rate_header_no_rule` | fix_only | yes | placed; a rate header no `rate_column` rule covers | 0 | 0 | 0 | 0 |
| 80 | `not_placed` | fix_only | yes | not on one printed row | 16 | 4 | 0 | 0 |
| 99 | `unexplained` | fix_only | yes | none of the above | **96** | **24** | 3 | 36.9 |
| | All | | | | 4,689 | | | |

4,689 = the design note's 6,425 less the 1,548 spreads S4a set absent and the 188 it decided. By fund (`q_s5_reasons.sql`):
`owner_rule_pending` Ares 910, Blue Owl 133, HPS 18 positions; `printed_total_not_read` Blue Owl 151, Apollo 190;
`margin_reading_no_all_in` Blue Owl 215, HPS 88; `read_input_unused` and `unexplained` Blue Owl only; the rest as in the design note.

**`unexplained`: 96 values on 24 positions, all Blue Owl, all four rate fields** (`q_s5_unexplained.sql`). They are floating-rate
preferred rows printed "S+ | 10.75%": the read holds a reference rate (SOFR) and neither a margin nor a PIK margin. B.3's written
condition for rank 60 does not cover "a reference rate alone"; the design note's query had a separate line for it (`61
reference_rate_only`) that B.3 does not list, and B.4 counted those rows under rank 60 (37 positions). I built B.3 as written, so 13
of the 37 floating preferred positions are `read_input_unused` and 24 are `unexplained`. Both are fix-only ledger findings. Widening
rank 60 to "a reference rate read" is a change to a reason and is the owner's call.

### Where the list differs from the design note, and why

| Design note | As built | Why |
|---|---|---|
| Rank 3 `no_fx_rate` | `currency_tag_unconvertible` (same condition) | Owner ruling: the KPW row is raised as a currency finding, not a missing FX rate |
| Rank 20 `pik_only_no_margin`, 1,548 | 0 rows | S4a sets these spreads `absent`. Kept as the approved reason for rows the built rule's narrower condition leaves out |
| Rank 30 `spread_total_rule`, 188 | not in the list | Built in S4a: the rows it decides are published values now, not unresolved |
| Ranks 33, 34 by condition | ranks 33, 34, 35 by the spread rule's own reasons | S4a writes `pik_above_printed_total`, `printed_total_differs`, `printed_total_not_read`; rank 35 is new and holds the 339 printed shapes not read plus the 2 "Inlcudes" rows (design rank 40 held 342 of these). Rank 33 holds 4, not 6, as `s4a_spread_rule_built.md` explains |
| Rank 40, 342 | 3 | The 341 moved to rank 35; the 3 left are Apollo PIK-only rows printing a reference rate |
| Rank 60, 37 | 13 (+ 24 in `unexplained`) | See above |
| Rank 50 a ledger group | not a finding | Owner 2026-12-14: "reference rate and spread, no all-in printed" waits for slice 8 |
| Ranks 10 to 80 on any reason | only on `text_not_read` | B.3 says they split `text_not_read`; a new reader reason then lands in `unexplained`, not in a fact-based reason |
| Field scope in words | field scope as data (`fields` column) | A reason never applies to a field outside its scope; `pik_printed_not_tagged` is scoped to all rate fields, not only the cash leg |
| Parameter seed per fund | not built | No reason needs a fund parameter today |

Not changed by this task: the status of the 303 R2b rows. The owner ruling says they "keep their rate absent"; today their rate is
`unresolved` (reason `text_not_read`). I gave them a reason that keeps them out of the ledger and did not change a status. Moving them
to `absent` is a pipeline change (a reading rule in `int_field_classed`), left for the owner to order.

## 3. The finding models

| Model | One finding is | `seen` | Id built from |
|---|---|---|---|
| `int_unresolved_value_finding` | fund, field, reason (only reasons with `in_ledger`) | `reason_id`, `reason_version` | `md5('unresolved_value' \| cik \| field \| reason_id)` |
| `int_owner_rule_pending_finding` | fund, unsigned class rule key with candidates; kind `owner` | `rule_key`, `rule_definition` (md5 of the key's seed rows, prose left out) | `md5('owner_rule_pending' \| cik \| rule_key)` |
| `int_absent_rate_finding` | fund, field (`interest_rate` or `spread`), group (only groups with `in_ledger`) | `group_id`, `group_version` | `md5('absent_rate' \| cik \| field \| group_id)` |

Each id is the first 16 hex characters, prefixed by the check in `ledger_finding`. No count, date or row list enters an id or `seen`. A
disposition on a group therefore holds for whichever rows fit it today, and reopens only when the reason's (group's, rule's)
definition changes; raise the seed's `version` when a condition changes.

**Pending rules against rank 10.** The pending-rule finding carries the rows. Rank 10 is still assigned in `int_unresolved_reason`, so
every unresolved value has exactly one reason, but the seed marks it `in_ledger` false and the unresolved-value detail leaves it out.
A test (`int_unresolved_reason_owner_rule_carried`) checks each rank-10 value is in the pending-rule detail and no value is in both.
The principal keys (R1a to R1d, R1d_unsure_basis, R4) are not unresolved values: the rule would empty a value published today. They
appear only in the pending-rule finding. R3a is included although the owner deferred it to slice 8: it is unsigned and has rows. The
finding then waits on the owner's "not signed, deferred" disposition, or on the signature.

**Absent rates.** Scope as the design note C.1: published, `LOAN`, fair value above zero, cost zero or above or none. Groups and
`in_ledger` (`q_s5_absent.sql`):

| Group (design code) | Field | Kind | Finding? | Positions | Latest positions | Latest FV, USD m |
|---|---|---|---|---|---|---|
| `all_in_printed_read` (C1) | interest_rate | fix_only | yes | 413 (Ares 279, BCRED 74, Blue Owl 35, Apollo 20, HPS 5) | 35 | 949.4 |
| `all_in_not_placed` (C9) | interest_rate | fix_only | yes | 10 | 0 | 0 |
| `all_in_printed_not_read` (C1b) | interest_rate | fix_only | yes | 128 (BCRED) | 23 | 905.1 |
| `all_in_spread_unresolved` (C4) | interest_rate | fix_only | no: the spread is an unresolved value already | 341 (Blue Owl 147, Apollo 194) | 23 | 1,304.6 |
| `all_in_spread_cell_blank` (C2a) | interest_rate | disposable | no: slice 8 | 68 (HPS) | 3 | 79.3 |
| `all_in_spread_header_unruled` (C2c) | interest_rate | fix_only | yes | 0 | | |
| `all_in_spread_no_column` (C2b) | interest_rate | disposable | no: slice 8 | 11,862 (Blue Owl 6,072, Apollo 5,790) | 928 | 53,752.8 |
| `all_in_nothing_printed_nonaccrual` (C3a) | interest_rate | disposable | yes | 310 (Ares) | 32 | 426.1 |
| `all_in_nothing_printed_accruing` (C3a) | interest_rate | disposable | yes | 21 (Ares 3, HPS 18) | 1 | 1.4 |
| `all_in_something_printed` (C3b) | interest_rate | fix_only | yes | 8 (Apollo) | 0 | 0 |
| `all_in_no_rate_column` (C3c) | interest_rate | disposable | yes | 0 | | |
| `spread_margin_printed_read` (D1) | spread | fix_only | yes | 22 | 0 | 0 |
| `spread_not_placed` (D9) | spread | fix_only | yes | 11 | 0 | 0 |
| `spread_reference_rate_no_margin` (D2) | spread | fix_only | yes | 0 | | |
| `spread_fixed_rate` (D3) | spread | disposable | no: a fixed-rate loan has no spread | 1,249 | 105 | 3,235.7 |
| `spread_nothing_printed` (D4) | spread | disposable | no: same rows as C3a | 331 | 33 | 427.5 |
| `spread_other_text_printed` (D5) | spread | fix_only | yes | 2 (Apollo) | 0 | 0 |

Against the design note: C4 528 -> 341 and C2b 11,675 -> 11,862 (the 188 S4a decided now have a spread); D3 749 -> 1,249 (the 1,548
PIK-only spreads S4a set absent include drawn loans whose rate R2a sets: fixed PIK coupons). C2c, C3c and D2 hold no row today; they
are kept so a row that fits them is a finding and not lost. D4 is the same rows as C3a: `q_s5_d4_overlap.sql` finds all 331 in the
two C3a groups.

## 4. The ledger before and after (`q_s5_ledger_ids.sql`, `q_s5_findings.sql`)

| Source | Before | After |
|---|---|---|
| `int_block_finding` | 83 | 83 |
| `int_text_rate_finding` | 62 | 62 |
| `int_text_class_finding` | 57 | 57 |
| `int_text_class_constraint_finding` | 53 | 53 |
| `int_text_name_finding` | 31 | 31 |
| `int_page_total_row_finding` | 10 | 10 |
| `int_industry_finding` | 9 | 9 |
| `int_row_coverage_finding` | 7 | 7 |
| `int_name_corrected_finding` | 1 | 1 |
| `int_maturity_page_finding` | 0 | 0 |
| `int_unresolved_value_finding` | - | 32 |
| `int_owner_rule_pending_finding` | - | 20 |
| `int_absent_rate_finding` | - | 18 |
| **All** | **313** | **383** |

**Id check: passed.** Every one of the 313 ids present before is present after, unchanged (0 missing; the md5 of each source's sorted
id list is identical before and after; before list `scripts/slice6/s5_ledger_ids_before.tsv`). 70 ids are new, all from the three new
sources.

New findings by source, with size (a position in two findings of one source counts twice):

| Source | Findings | Positions | Sum of `fair_value_latest`, USD m | Sum of `fair_value_all`, USD m |
|---|---|---|---|---|
| `int_absent_rate_finding` | 18 | 925 | 2,664.4 | 26,773.9 |
| `int_owner_rule_pending_finding` | 20 | 1,540 | 7,250.4 | 68,772.7 |
| `int_unresolved_value_finding` | 32 | 597 | 4,787.9 | 31,876.7 |

Pending owner rules per key and fund (`q_s5_pending.sql`): R3a Ares 716 positions, Blue Owl 118; R3b Ares 181, Blue Owl 15, HPS 18;
R2a_unsure_basis Ares 13; R1a Blue Owl 31, Apollo 3; R1b BCRED 24, Blue Owl 23, HPS 5; R1c Ares 1, Blue Owl 1, HPS 16; R1d Ares 17,
Blue Owl 73, Apollo 4, HPS 21; R1d_unsure_basis Apollo 1; R4 BCRED 259. The largest by `fair_value_latest`: R3a Ares (2,051.5), R1d
Blue Owl (1,611.6), R1c Ares (1,237.1, one position at 2023-06-30), R1d Ares (1,152.8).

`fair_value_latest` is taken on the finding's own latest report date (spec 2.6), so a finding whose rows stop in 2024 is sized at
2024. Size is in `ledger_finding_size`, joined on `finding_id`; it is not part of `seen` or the id.

## 5. Runs

| Run | Result |
|---|---|
| `dbt parse` | ok |
| `dbt build --select unresolved_reason absent_rate_group int_owner_rule_pending_detail+ int_reason_fact+ --exclude-resource-type unit_test` | PASS=94 WARN=0 ERROR=0 SKIP=0 TOTAL=94 |
| `dbt test` of the three new unit tests and `ledger_finding_models_listed` | PASS=4 WARN=0 ERROR=0 TOTAL=4 |
| `scripts/model_map.py`, then `--check` | 247 models, problems 0; current |
| `pytest pytests -q` | 752 passed (745 before; 7 new: 5 in `test_s5_reasons.py`, 2 in `test_text_models_no_production.py`) |
| CI fixture build (`ci/run_fixture_build.py`, new empty folder) | exit 0, "fixture build passed". Step 4 PASS=3; build PASS=1876 WARN=6 ERROR=0 TOTAL=1882 (the six standing warnings); empty run PASS=2; step 7 PASS=182; second build PASS=170; ids identical across two builds for all ten compared models, the new ones with 22, 1 and 2 ids |

## 6. Deviations and decisions to know

- **Allowed reader of the class candidates widened by one.** `test_nothing_reads_the_class_value_models_yet` held the readers of
  `int_class_value_candidate` / `int_field_classed` to two models. The pending-rule finding cannot exist without reading the
  candidates, so `int_owner_rule_pending_detail` (a finding_detail model; nothing published is built from it) is added to the set.
  The test still fails if a mart, a `cmp_` model or a read model reads them. `int_reason_fact` takes `r2b_applied` from the
  observation table's rule id, so it does not read `int_field_classed`.
- **Size is a separate model** (`ledger_finding_size`), not columns of `ledger_finding`, so `ledger_finding`'s columns and the older
  sources are untouched. The macro gains an optional `size` key on the three new entries only.
- **The ledger models have no `config.meta.kind`**: no model in `models/ledger/` has one and `model_map.py` asks it only of
  intermediate models. I followed the folder.
- **The fixture has 25 new findings** and `ci_fixture_expected_ledger` lists every fixture finding, so all 25 are added as `open`.
  22 are unresolved values, mostly `unexplained` (fixture gics, footnote and no-rule industry values the five funds do not have): a
  live example that the list fits today's five funds only.
- R3a is in the pending-rule finding though deferred to slice 8; see section 3.
- The rank of the absent groups is data in the seed but the order of conditions is the CASE in `int_absent_rate_group`; a pytest
  holds the two in step. For reasons the order IS the seed's rank (the model takes the lowest rank of the reasons that hold).

## 7. Counts that moved

No existing test, ceiling or pin moved. The CI fixture's ledger test (`ci_fixture_expected_ledger`) failed with 25 rows on the first
fixture run, as expected: the 25 new fixture findings. They are now listed as `open`. The three new finding models declare
`ci/run_fixture_build.py` as an outside reader (the model map requires it).

## 8. Not built from S5 or S10a (separate tasks)

- S5 "unresolved rows" (rows with no decided role, 315 in spec 2.4).
- S5 "corrections not applied" (deferred, failed, rejected).
- S5 industry rulings: the Blue Owl fill from another filing (13), the named buckets for BCRED and Apollo rows, the "filled from
  issuer" status, and fill traceability (donor detail model and its test).
- S10a inventory of open owner items with no rows (definition questions, `c9_owner_sign_off.md` open items, `slice_f_owner_review.md`,
  `owner_review_*.md`, `HANDOFF.md` owner items, comparison causes `owner_review`), and the S10a guard pytest (a rule key neither signed
  nor behind an open finding).
- S8 for the nine (ten) older finding models: they have no row list yet and are not sized.
- S9 status file, S6 checks, S7 ceilings, the lost-value guard (slice 9).
- The status change of the 303 R2b rows to `absent` (section 2).

## 9. Not run, limits

- No full build. The selective build covered the new models, their tests and every ledger model; the older finding models were not
  rebuilt (they read nothing new).
- No page was read. The facts are our readers' output: a header the page layer misses makes "no rate column" or "nothing printed"
  hold wrongly, and a disposable group can then close a real gap. Each disposable group needs the owner's page sample before it is
  disposed (slice 7).
- A finding closed, or no finding at all, does not show a value is right. No reason here detects a wrong rate on the right row.
- `fair_value_latest` and `fair_value_all` sum the published fair value of the positions; they order the queue and measure nothing
  about error.
- No comparison with production. No paid model call.
