# Slice 6, S0: measurements before anything is built

Measured 2026-12-14 on branch `warehouse-slice-6`. Nothing was built and no model changed.

Basis for every count: `target/warehouse.duckdb`, the full build of 2026-12-11 17:43 UTC (tree of `dev` at
`710df08f`; later commits on `dev` are documents only). Five v0.5 funds, 2022-09-30 to 2026-09-30. Queries are in
`scripts/slice6/`, run read-only from the `warehouse/` folder with `scripts/slice5/run_sql_db.py`. "Published
positions" are rows of `int_row_corrected` with `is_published`: 63,784.

A count here is a count. None of it shows that a value is right.

## 1. Unresolved values and the reason list

### 1.1 What is unresolved today (`q_s0_1a_status_reason.sql`)

| Reason today | Values | Fields |
|---|---|---|
| `text_not_read` | 6,218 | all-in rate 1,895, cash rate 1,895, spread 2,428 |
| `pik_printed_not_tagged` | 3 | cash rate |
| `values_differ` | 2 | all-in rate, cash rate |
| `no_fx_rate` | 1 | dollar principal |
| Total | 6,224 | on 2,433 published positions |

Withdrawn by a correction: 57 values (all-in rate 15, PIK rate 13, shares 15, spread 14).

The spec (2.3, 2.4) says 6,206 of 6,212. The same build gives 6,218 of 6,224. The spec's figure is not reproduced;
cause not looked for.

### 1.2 Which rows they are (`q_s0_1b_not_read_action.sql`, `q_s0_1c_not_read_facts.sql`)

`text_not_read` is not "a row with no rate". It is given by three rate actions that need printed text
(`action_field.unread_input`):

| Population | Positions | Unresolved fields | What the action waits for |
|---|---|---|---|
| A PIK tag and no other rate tag (`pik_tag_only`) | 1,895 | all-in rate, cash rate, spread | the printed rate type and the loan class |
| A spread tag and a PIK tag (`spread_with_pik`) | 533 | spread | the printed total margin |

Per fund: Ares 1,201 (all `pik_tag_only`), Blue Owl 775, Apollo 284, HPS 168, BCRED 0.

A row with no rate fact at all is `absent`, reason `no_fact`. It is not unresolved and no finding covers it. See 1.5.

### 1.3 The spec's six reasons applied as written (`q_s0_1e_reasons.sql`)

Reasons 3 and 4 (`no_rate_column`, `rate_blank_spread_given`) need page facts that no model computes yet. Here a row
with anything printed in the rate columns counts as reason 5, and the rest fall to `unexplained`.

| Order | Reason | Kind in the spec | Positions |
|---|---|---|---|
| 1 | `equity_no_rate` | disposable | 1,085 |
| 2 | `undrawn_no_rate` | disposable | 13 |
| 3, 4 | not testable yet | disposable | - |
| 5 | `rate_present_not_read` | fix-only | 1,128 |
| 6 | `unexplained` | fix-only | 202 |

**The list does not fit these rows.** Of the 1,085 positions that `equity_no_rate` would take, 934 have a rate or a
reference rate printed on their row that the printed-rate read (`int_text_rate_read`) already holds: Ares 897
preferred and common equity rows with a printed all-in rate, Blue Owl 37. A disposition on that reason would close
rows whose value is on the page.

### 1.4 What the printed-rate read already holds for these rows (`q_s0_1e_reasons.sql`)

The text layer was built after the rate actions were written. For most of these rows it holds the input the action
waits for.

| Code | What `int_text_rate_read` holds | Positions | Latest date: positions | Latest date: fair value, USD m |
|---|---|---|---|---|
| a | PIK tag only; an all-in rate is printed and read | 1,202 | 82 | 2,652.7 |
| b | PIK tag only; a reference rate and a PIK margin are read | 208 | 10 | 85.6 |
| c | spread and PIK; the spread legs are read | 190 | 23 | 2,326.7 |
| d | a reference rate is read, no margin | 471 | 42 | 1,834.3 |
| e | nothing printed on the row | 353 | 22 | 1,107.2 |
| f | no printed-rate row | 4 | 0 | - |
| | Total | 2,428 | 179 | 8,006.5 |

"Latest date" is each fund's own latest report date. Fair value is a sort key, not a measure of error.

Per fund, code: Ares a 1,201. Blue Owl b 120, c 164, d 276, e 215. Apollo a 1, c 26, d 195, e 58, f 4. HPS b 88,
e 80.

Reading: codes a, b and c (1,600 positions, 66 pct) are fix-only and probably one field rule each, because the input
is already in the warehouse. Codes d, e and f (828 positions) are the candidates for a real reason list, and need the
page facts (is there a rate column, is this row's cell blank) that S4 would build.

### 1.4a Correction, same day: most of these already have a rule waiting for the owner's signature

Section 1.4 and item 1 of section 6 say codes a, b and c need "three field rules". That was wrong for the PIK-only
rows. Text slice C (2026-11-29) already built the readings as candidates (`int_class_value_candidate`), applied only
when the owner signs the rule key in seed `class_value_rule_signed`, which is empty. The sheet is
`docs/c9_owner_sign_off.md`. Measured with `q_s1_candidates.sql`:

| Rule | What it would set | Positions | State on the sheet |
|---|---|---|---|
| R2a | all-in rate = the PIK rate on a debt row with no printed reference rate | 487 (+13 unsure basis) | do not sign until 15 Blue Owl rows at 0.48 are examined |
| R2b | spread = the PIK rate on a debt row with a printed reference rate | 303 | can be signed |
| R3a | all-in rate = the PIK dividend on preferred equity | 834 | the owner's question: is a PIK dividend an all-in rate |
| R3b | the same on common equity and fund rows | 214 | do not sign; wait for R3a |

That is 1,548 of the 1,895 PIK-only positions (rate) and 303 spreads. They are unresolved because a decision is
pending, not because the reader lacks the text. In the ledger they are findings whose next step is the owner's.

Not covered by any candidate: the 533 `spread_with_pik` positions (the printed total margin; code c holds 190 of
them) and about 347 PIK-only positions no rule reaches. A new rule is needed only for these.

### 1.5 Rates that are absent, not unresolved (`q_s0_1d_absent_rate.sql`)

27,027 published positions have no all-in rate and are not flagged by anything (`absent`: `no_fact` 26,975,
`nil` 52). The spec's "no rate" reasons describe these rows, not the unresolved ones.

| Group | Positions |
|---|---|
| Equity, fund, cash, other classes | 7,475 |
| Loan, fair value at or below zero or negative cost (undrawn) | 6,391 |
| Loan, drawn, spread given, no all-in rate printed (Blue Owl 5,908, Apollo 5,767, BCRED 128, HPS 68) | 11,871 |
| Loan, drawn, **an all-in rate is printed and read by the text layer, the field is empty** (Ares 279, BCRED 74, Blue Owl 35, Apollo 20, HPS 5) | 413 |
| Loan, drawn, no spread, nothing printed (Ares 317, Blue Owl 311, Apollo 231, HPS 18) | 877 |

Equity rows with a printed rate and an empty field: 52 (Ares 49, others 3).

The 413 and the 877 are the doubtful ones. The 11,871 are the known Blue Owl and Apollo pattern (reference rate plus
spread, no all-in rate filed).

## 2. The warning tests

Table: `s0_test_table.csv`, summary `s0_test_table.md`, script `scripts/slice6/s0_test_table.py.txt`. Made by a
subagent from `run_results.json`, `manifest.json` and each test's SQL. No SQL was executed. I checked the count and
read the list of tests proposed as findings; I did not re-read each test.

149 tests warn (147 at a ceiling above zero, 2 warn-only). 289 more pass at a ceiling of zero.

| Group | Tests | Failures today | Treatment | Spec 2.5 said |
|---|---|---|---|---|
| Comparison with production | 55 | 98,177 | pin | 53 |
| Bookkeeping | 33 | 5,873 | pin | 42 with parsing |
| Page and layout parsing | 13 | 10,609 | pin | |
| Held for slice 9 (`one_*`) | 5 | 527 | pin | 5 |
| Reader coverage | 32 | 53,702 | finding | 49 with value doubts |
| Value doubts | 11 | 638 | finding | |

- `filed_fair_value_no_fact` (2,009) and `filed_fair_value_differs_corrected` are comparison, not findings: they read
  production's rows against the filing.
- `reference_rate_code_not_mapped` (43,437) is the largest finding source and no planned check covers it.
- About 20 of the 43 need a finding model of their own; the rest fold into "unresolved values by reason" and
  "unresolved rows".
- Seven page tests are in parsing and could be reader coverage; marked uncertain in the table.
- The pinned comparison tests include causes marked `owner_review` and `not_yet_explained`: a pin holds an open item
  still, it does not settle it.
- Three tests have a count and no row list (the two block tests, `text_rate_unread`): S8 cannot size them from rows.

## 3. Maturity (`q_s0_3a_maturity_cells.sql`, `q_s0_3b_maturity_not_date.sql`, `q_s0_3c_maturity_detail.sql`)

Every published position that has a page row (63,724) was looked up in the column whose header names a maturity.

| Fund | Published, on a page row | Cell is a date | Cell is "N/A" | No cell | Date cells with a maturity held today |
|---|---|---|---|---|---|
| Ares | 21,191 | 15,657 | 0 | 5,534 | 0 |
| BCRED | 15,530 | 14,467 | 0 | 1,063 | 8 |
| Blue Owl | 10,527 | 7,330 | 926 | 2,271 | 1 |
| Apollo | 8,034 | 7,781 | 247 | 6 | 7,779 |
| HPS | 8,442 | 8,147 | 0 | 295 | 0 |
| Total | 63,724 | 53,382 | 1,173 | 9,169 | 7,788 |

- **Gain from the rule: about 45,600 positions** get a maturity that have none today.
- Every cell that is not a date is the text "N/A". No other content.
- No row has two maturity cells.
- **Precision.** Ares and Blue Owl print month and year only ("10/2028"): 22,984 cells. BCRED, Apollo and HPS print a
  full date. The rule must store a month precision for the first two.
- **Page against the value held.** Apollo: 7,779 of 7,779 equal. BCRED: 8 of 8 equal. Blue Owl: 1 differs (a
  correction against a month-only cell; to read at S1).
- **Rows with no date.** "N/A" and "no cell" are equity, fund and cash rows, except: Blue Owl 2,240 loan rows with no
  cell (its unfunded commitments table, which has no maturity column), Blue Owl 5 loan rows with "N/A", Ares 18 loan
  rows with no cell. The 23 are the rows to read at S1.
- 60 published positions (Ares 10, Apollo 50) are not in `int_page_position` as published and were not looked up.

## 4. The new checks

| Check | Count today | Query | Note |
|---|---|---|---|
| Rate outside 0 to 40 (all-in, cash, PIK, spread) | 0 | `q_s0_4a_value_checks.sql` | highest all-in rate 19.74, highest spread 16.0 |
| Printed number against tagged number | 47 differ; 801 printed with no tag; 88,201 equal | `q_s0_4b_number_tag_legs.sql` | Ares 19, Apollo 11, BCRED 9, Blue Owl 8, HPS 0 |
| Cash plus PIK not equal to all-in | 0 | `q_s0_4b_number_tag_legs.sql` | `int_rate_legs_check` has no row |
| Concept set changed against the prior quarter | 16 fund-dates | `q_s0_4d_concept_set.sql` | Apollo 5, HPS 5, Ares 2, BCRED 2, Blue Owl 2 |
| Sum of pct of net assets out of range | not countable yet | `q_s0_4c_negatives_pct.sql` | only BCRED (16 dates, sums 163.7 to 219.1) and Blue Owl (8 dates, 180.3 to 196.6) have the field; the range is production's and is not read yet |
| Negative fair value | 3,552 | `q_s0_4a_value_checks.sql` | see below |
| Negative cost | 3,446 | `q_s0_4a_value_checks.sql` | see below |
| Fair value over 10 times cost | 53 | `q_s0_4a_value_checks.sql` | Ares 32, Blue Owl 11, Apollo 8, BCRED 1, HPS 1 |
| Value present last quarter, absent now | 2,505 values in 321 fund, field, quarter groups | `q_s0_4e_lost_value.sql` | see below |

**Negative values.** 4,378 positions have a negative fair value or cost. They are in Blue Owl, Apollo and HPS only,
and nearly all are unfunded commitments (both negative, or negative fair value with no cost, or negative cost with
zero fair value). The rows that do not look like that:

| Pattern | Positions |
|---|---|
| Negative fair value, positive cost | 56 (Blue Owl 19, Apollo 31, HPS 6) |
| Negative cost, positive fair value | 154 (HPS) |

A check on "any negative" would raise 4,378 rows. A check that excuses the unfunded patterns raises 210.

**Lost values.** The warehouse has no position identity until slice 9, so this was measured on production's
`position_id` (`fact_observation`), the same dependency as the five `one_*` tests. Positions published on two
consecutive dates of a fund: 47,541. Lost values per fund: Blue Owl 1,021 (505 of them pct of net assets, the tag
Blue Owl dropped from 2026-03-31), Ares 529, HPS 389, Apollo 387, BCRED 179. Largest fields: PIK rate 385, spread
371, all-in rate 284, cash rate 284, principal 259. Many will be legitimate (a PIK toggle ends, a loan is repaid).

## 5. Rule coverage against production's ledger

Map: `s0_rule_coverage_map.csv`, summary `s0_rule_coverage_map.md`, script `scripts/slice6/s0_rule_coverage.py.txt`.
Made by a subagent that read each production rule and each warehouse check. Conditions were compared, not rows. I
did not re-read the 56 rules.

Batch `b1116a`, ledger `data/output/batches/b1116a/findings_ledger.csv` (2026-11-16). Five funds, any quarter: 56
rules, 488 findings (444 closed, 44 not).

| Grade | Rules | Findings |
|---|---|---|
| `same_test` | 5 | 38 |
| `planned_slice6` | 12 | 110 |
| `by_name` | 18 | 216 |
| `none` | 21 | 124 |

Rules with no warehouse check, and the subagent's recommendation (the owner rules on each):

| Recommendation | Rules (findings in b1116a) |
|---|---|
| Port in slice 6 | X06 (35), pct_of_net_assets_identity (10), fmt_principal_amount (2), fmt_principal_amount_usd (1) |
| Port later | B02 (8), PP02 (2), FX02 (6), FX03 (5), C04 (5), cost_conservation (3), E04 (2), F11 (2), F30 (2), income_identity (2), nav_identity (1) |
| Not needed | PP03 (18), C006 (1), text_pathway (14), anchor_missing (2), X08 (1), agentA_reference_uncorroborated (2) |

- **Largest gap:** production's X02 (49), C01 (3) and dl_rate_fill (4) flag a credit row with no rate. Nothing in
  the warehouse, built or planned, does. This is the same gap as section 1.5.
- The warehouse's spread bound is 40; production's is 15 (C115, fmt_basis_spread).
- Production uses three ranges for the sum of pct of net assets (50 to 250, above 225, 50 to 400). S6 must pick one.
- The five `same_test` matches are ceiling tests today, not ledger findings, and each differs in threshold or scope.
- A rule that fired only on other funds is outside the map and can still be dropped silently when the scope widens.

## 6. What this changes in the plan (for the owner)

1. **Reason list (S4).** The spec's six reasons do not fit the unresolved rows. Proposed instead: first use the text
   layer for codes a, b and c (three field rules, fix work, no reason needed), then write reasons for what is left
   (codes d, e, f: 828 positions), with the page facts S4 builds.
2. **`equity_no_rate` must not be disposable as drafted.** 934 of its 1,085 rows have a printed rate.
3. **Absent rates (1.5).** Decide whether a drawn loan with no rate enters the ledger. The 413 with a printed rate
   that the field does not hold are reader gaps. The 877 with nothing printed are unexamined.
4. **Maturity (S1).** Simple as planned; add month precision for Ares and Blue Owl.
5. **Negative values (S6).** Excuse the unfunded patterns, or the check raises 4,378 rows.
6. **Lost-value guard (S5).** It depends on production's position ids until slice 9, and adds about 321 findings,
   doubling the ledger. Options: build it now on production's ids, or hold it for slice 9 like the `one_*` tests.
7. **Two checks find nothing today** (rate outside 0 to 40; cash plus PIK against all-in). They are cheap guards, not
   sources of findings.

## 7. Limits

- One build, one day. No page was read by a person.
- The text-layer codes of 1.4 are what our own reader saw. A rate heading the reader missed shows as "nothing
  printed".
- Reasons 3 and 4 of the spec were not tested: the facts they need do not exist yet.
- The lost-value count inherits any error in production's position matching.
- Fair values are sums of the warehouse's own values; all-quarter sums count a position once per quarter.
