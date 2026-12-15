# Slice 6, S4: reasons design (spread with PIK, the reason list, absent rates)

Written 2026-12-14 on branch `warehouse-slice-6`. Read-only: nothing was built, no model, seed, test or macro changed.
For owner review. Plan: `docs/2026-12-11-slice-6-plan.md` (task S4 and the owner rulings after S0 and after S1 to S3).
Spec: `docs/2026-12-11-slices-6-7-spec.md` sections 2.3 and 2.4.

Basis for every count: `target/warehouse.duckdb` as left by today's builds (file written 2026-12-14 13:28; branch head
`2cc9b3ca`, "placeholder texts are not values"). Queries: `scripts/slice6/q_s4_*.sql`, run read-only from `warehouse/`
with `scripts/slice5/run_sql_db.py`. A count is a count. It does not show that a value is right. No page was read by a
person: every statement about "what the page prints" is what our own page layer (`int_page_*`, `int_text_cell`) and
printed-rate read (`int_text_rate_read`) hold. Anything marked "predicted" or "inferred" was not built or not read in
code.

Funds (SQL uses the cik):

| CIK | Fund | Latest report date | Published positions there | Fair value there, USD m |
|---|---|---|---|---|
| 0001287750 | Ares Capital | 2026-09-30 | 1,422 | 29,212.6 |
| 0001803498 | BCRED | 2026-06-30 | 1,234 | 77,664.0 |
| 0001812554 | Blue Owl Credit Income | 2026-09-30 | 807 | 35,114.1 |
| 0001837532 | Apollo Debt Solutions | 2026-09-30 | 786 | 26,035.7 |
| 0001838126 | HPS Corporate Lending | 2026-06-30 | 796 | 24,178.0 |

(`q_s4_latest_dates.sql`.) "Latest" in every table below means each fund's own date in this table. Fair value is a
sort key, not a measure of error.

## 0. In short

- **Part A.** On a loan tagged with both a spread and a PIK rate, the published spread is the tagged spread or the
  tagged spread plus the tagged PIK, whichever equals the total margin the page prints. If the page shows neither, or
  the PIK is larger than the printed total, or the printed total is not read, the spread stays unresolved with a
  reason. Recommended as a reading rule (no signature key): the two funds' wrappers already declare this reading,
  and the owner's 2026-11-27 definition (spread = total margin) settles its meaning. Today it decides 188 of the 533
  positions; reading rules for the printed shapes not yet read would let it decide about 314 more (predicted); 31
  stay unresolved.
- **Part B.** Every unresolved value today gets one of 14 reasons that hold on today's rows. **`unexplained`: 0
  values.** That zero is partly by construction (the list was written against these rows); it is the starting point,
  not a result. The largest groups: spread on a PIK-only row with no reference rate printed (1,548 positions), waiting
  for the owner on R3a, R3b, R2a_unsure_basis (1,061), margin reading with no all-in rate printed (303), a printed
  number no rule reads (342), Part A (188).
- **Part C.** 13,161 drawn loans have no all-in rate. 11,675 of them (Blue Owl, Apollo) print a reference rate and a
  margin and no all-in rate anywhere in the filing: no schedule of either fund has an all-in column by our reader
  (15 of 15 filings each). 413 print an all-in rate that the read holds and the field does not take; 128 (BCRED) print
  one the read does not hold. 331 print nothing in any rate column (310 of them Ares non-accrual loans).
- **Contradicts S0:** BCRED's 128 are not "spread given, no all-in printed": the all-in column prints "12.09% PIK" and
  similar. Of S0's 877 "no spread, nothing printed", about 528 (Blue Owl 311, Apollo 217) print a margin; their spread
  is unresolved, not absent. And signing R2a left the spread unresolved on all 487 positions it decided.

## Part A. Loans tagged with a spread and a PIK rate (`spread_with_pik`)

### A.1 Which rows (re-measured)

Macro `field_rule` sets `spread_with_pik` where a spread above zero and a PIK rate above zero are read on a row. Only
two funds declare the action that waits for the printed margin, `printed_margin_cash_plus_pik` (`q_s4_reading_rules.sql`):
Blue Owl and Apollo. In the other three funds a row with both tags publishes the tagged spread (A.9).

Published positions with an unresolved spread, by population (`q_s4_a_population.sql`, `q_s4_a_other.sql`):

| Fund | spread_with_pik | pik_tag_only | Other |
|---|---|---|---|
| Ares | 0 | 1,193 | 8 (a correction supplies the PIK) |
| Blue Owl | 315 | 245 | 0 |
| Apollo | 216 | 66 | 2 (spread tagged, PIK from a correction) |
| HPS | 0 | 79 | 1 (a correction supplies the PIK) |
| All | 531 | 1,583 | 11 |

Counting the corrected PIK, `spread_with_pik` is **533** (Blue Owl 315, Apollo 218), as S0 said. All 533 are classed
`LOAN`; on all of them the all-in rate is absent (no rate tag), not unresolved.

### A.2 What the page prints and what the read holds (`q_s4_a_shapes.sql`, `q_s4_a_cell_status.sql`)

Text of the row in the rate columns a `rate_column` rule names, as shapes (numbers as #):

| Fund | Printed shape (example) | Positions | Dates | Tag spread T / tag PIK P | Read holds (`spread_status`) |
|---|---|---|---|---|---|
| Blue Owl | "S+ \| 3.18% \| 2.50%" (cash and PIK in two cells) | 164 | 2025-03 to 2026-09 | 3.18 / 2.50 | `sum_of_legs`, total 5.68 |
| Blue Owl | "SR + 6.50% (2.50% PIK)" and S+, E+, L+ variants | 144 | 2023-03 to 2024-12 | 6.50 / 2.50 | `not_printed`: the first number has no reading rule |
| Blue Owl | "12.00% (6.00% PIK)" (no reference rate) | 7 | 2023-03 to 2024-09 | 12.00 / 6.00 | `not_printed` |
| Apollo | "S+615 Cash plus 1.24% PIK, 1.00% Floor" and SONIA, E variants | 138 | 2023-03 to 2026-09 | 6.15 / 1.24 | `not_printed`: the margin has no reading rule |
| Apollo | same shapes, BBSW, L, SARON, STIBOR, E | 20 | 2023-03 to 2026-09 | 5.75 / 3.00 | `sum_of_legs`, total 8.75 |
| Apollo | "S+1000 (includes 2.00% PIK)" and Includes variants | 54 | 2023-06 to 2025-03 | 10.00 / 2.00 | 46 `not_printed` (no rule for these spellings; the reader keeps case), 4 `sum_of_legs`, 4 `constraint_cash_margin_negative` |
| Apollo | "STIBOR+475 (Inlcudes 5.00% PIK)" (misspelt) | 2 | 2024-12, 2025-03 | 4.75 / 5.00 | `cash_leg_only`, 4.75 |
| Apollo | "S+225 Cash plus 2.75% PIK, 0.50% PIK"; "S+450 PIK" | 4 | 2026; 2023-12 | | `not_printed` |

What the forms mean: "S+ | A | B" prints the cash margin A and the PIK margin B apart, and the filer tags A as the
spread; the total margin is A+B = T+P. "X+A% (B% PIK)" and "X+N (includes B% PIK)" print the total first; the filer
tags the total, so the total is T. "X+N Cash plus B% PIK" prints the cash part in basis points; the total is
N/100 + B = T+P.

### A.3 What production does (read in code)

`pipeline/bdc_xbrl_html_bridge.py`, `apply_ixbrl_field_status_overlay`, lines 1444-1463. The spread becomes spread + PIK
(label `basis_spread:cash_plus_pik_margin`) where all of these hold:

- the fund's wrapper sets `printed_margin_reading` (`printed_margin_funds()`);
- `asset_category` is `LOAN`;
- `reference_rate_status` is `value` (a reference rate code printed in the fund's named reference-rate column);
- spread > 0 and PIK > 0;
- abs(printed margin - (spread + PIK)) <= 0.011 and abs(printed margin - spread) > 0.011 (`_MARGIN_TOL = 0.011`).

The printed margin is `printed_margin()` (lines 436-466): basis points after the code in the named cell ("S+325 Cash plus
3.00% PIK" gives 6.25), "A% (B% PIK)" or "A% (incl B% PIK)" gives A, one figure gives that figure, two figures in two
cells give their sum, anything else is not read. Where the test fails, or the margin is not read, production keeps the
tagged spread. So production publishes T on every row it cannot read. This note does not compare with production; it
is stated only so the owner can see what the action was ported from.

### A.4 The rule (proposed)

Owner's standing definition (2026-11-27, `docs/c9_owner_sign_off.md`, R2b "Rests on"): `spread` is the total margin.
`pik_spread` and `spread_cash` are the legs (text slice L task L0).

For a published position in `spread_with_pik` (corrected spread T > 0, corrected PIK P > 0), in a fund that declares
`printed_margin_cash_plus_pik` on the report date, in the debt family of the class read:

1. The printed total M is `int_text_rate_read.spread` where `spread_status` is `sum_of_legs` (both legs read on the
   page, so the page has stated how the PIK relates to the margin). Any other status: unresolved,
   `printed_total_not_read`.
2. P > M + 0.011: unresolved, `pik_above_printed_total` (the page prints a PIK part larger than the total margin).
3. abs(M - (T + P)) <= 0.011 and abs(M - T) > 0.011: spread = T + P.
4. abs(M - T) <= 0.011: spread = T.
5. Otherwise: unresolved, `printed_total_differs`.

Why `sum_of_legs` only: on a `cash_leg_only` row the reader has seen a margin but not the PIK leg the tags say exists.
Taking T there could publish the cash part as the total. The two misspelt Apollo rows fall here.

The published spread is always one of the two tagged numbers. The page only chooses between them; it never supplies a
number of its own. The rule does not set `interest_rate`, `pik_rate` or the legs.

### A.5 What it decides (`q_s4_a_predict.sql`)

| Fund | Outcome | Positions | Latest positions | Latest fair value, USD m |
|---|---|---|---|---|
| Blue Owl | spread = T+P, read today | 164 | 22 | 2,219.5 |
| Apollo | spread = T+P, read today | 20 | 1 | 107.2 |
| Apollo | spread = T, read today | 4 | 0 | - |
| **Decided once built** | | **188** | **23** | **2,326.7** |
| Blue Owl | spread = T, once "A% (B% PIK)" is read (predicted) | 144 | 0 | - |
| Apollo | spread = T+P, once "N Cash plus B% PIK" is read (predicted) | 137 | 23 | 1,304.6 |
| Apollo | spread = T, once lower-case "(includes B% PIK)" is read (predicted) | 33 | 0 | - |
| **Decided after reading rules for those shapes (predicted)** | | **314** | **23** | **1,304.6** |
| Apollo | unresolved, PIK above printed total ("S+265 (Includes 2.75% PIK)") | 17 | 0 | - |
| Blue Owl | unresolved, no reference rate printed ("12.00% (6.00% PIK)": a fixed coupon tagged as a spread) | 7 | 0 | - |
| Apollo | unresolved, cash leg only read (misspelt "Inlcudes"; P 5.00 > M 4.75 too) | 2 | 0 | - |
| Apollo | unresolved, two PIK figures ("S+225 Cash plus 2.75% PIK, 0.50% PIK") | 2 | 0 | - |
| Apollo | unresolved, "S+450 PIK" not read (spread and PIK both 4.5, the PIK from a correction) | 2 | 0 | - |
| Apollo | unresolved, printed total is neither (the spread value is 555: a scale problem upstream) | 1 | 0 | - |
| **Left unresolved** | | **31** | **0** | - |

The 314 are a prediction: M was estimated by a regex in the query, not by a reader. They need `rate_role` rules for
those shapes, accepted the usual way (text slice R: rule proposals, wrapper copies, `accepted_rules_to_wrappers.py`).
That is text-rule work, not part of this rule. Once those rules exist, this rule decides the rows with no change.

### A.6 Signature or reading rule

Recommendation: **a reading rule, no signature key.**

- The class candidates (`int_class_value_candidate`, seed `class_value_rule_signed`) exist for changes that rest on the
  class read, where a person must judge a meaning (is a PIK dividend an all-in rate). Here the class is a guard only
  (all 533 are `LOAN`), and the meaning is already settled twice: the funds' wrappers declare
  `printed_margin_cash_plus_pik`, and the owner defined spread as the total margin.
- Every row it decides carries its own page evidence: the printed total equals one of the two tagged numbers, within
  0.011. A row whose page says otherwise is not decided.
- What the owner approves is this design: the five steps of A.4 and the must-not rows of A.7. That approval is the
  gate; a signature seed would add a second switch with nothing new behind it.

One point is new and needs the owner's explicit yes: step 4 (spread = T where the page shows the total equals the
tag). The action as written (`action_field.csv`) describes only the T+P case; production publishes T silently on every
row it cannot read. Step 4 publishes T only where the page confirms it.

If the owner prefers a signature anyway, the rule fits the candidate pattern with one key (`R5`, effect
`set_printed_total`), at the cost of a second place where the same reading is declared.

### A.7 Build tasks (proposed)

1. **Model `int_spread_printed_total`** (kind `pipeline`, folder `models/intermediate/class/` beside
   `int_field_classed`; not named `int_text_*`). One row per published position in `spread_with_pik` whose corrected
   spread is unresolved, in a declaring fund. Reads `int_field_corrected` (T, P after corrections), `int_text_rate_read`
   (M, `spread_status`, `spread_rule_id`), `int_class_position` with `class_category` (family debt), `stg_reading_rule`
   (the action on the report date and its `rule_id`). Columns: key, cik, report_date, t_spread, pik_rate,
   printed_total, spread_status, decision (`tag_spread`, `tag_spread_plus_pik`, `unresolved`), value, reason
   (`printed_total_equals_tag`, `printed_total_equals_tag_plus_pik`, `printed_total_not_read`,
   `pik_above_printed_total`, `printed_total_differs`, `not_debt`), reading_rule_id, text_rule_id.
   It must sit after the corrections: `int_text_rate_read` reads `int_field_normalised`, so the rule cannot go into
   `int_field_rule` or macro `rate_reading` (a cycle; the same graph fact as `docs/s1_maturity_design.md` 2.1).
2. **`int_field_classed`**: a second overlay, field `spread`, from rows with decision not `unresolved`: value, rule =
   reading_rule_id, reason `printed_total`, applied true. Header updated: "values set on the corrected side: signed
   class rules and the printed total margin".
3. **`int_observation_field`**: for an applied row take the reason from `int_field_classed.reason` (today it writes
   `candidate_signed` for every applied row). Rule id = the fund's reading rule id. The undecided rows keep status
   `unresolved` and get their reason from Part B.
4. **Seed `action_field.csv`**: the note of `printed_margin_cash_plus_pik` says where it is decided now.
   `unread_input` stays: `int_field_rule` still cannot decide it.
5. **Tests.** Unique key; accepted values of decision and reason; a data test that every decided value equals T or
   T+P exactly; a pinned count of decided rows (188) in `dbt_project.yml` with its reason. Unit test rows:
   - a. "S+ | 3.18% | 2.50%", T 3.18, P 2.50, M 5.68 (`sum_of_legs`): 5.68.
   - b. "S+1000 (includes 2.00% PIK)", T 10.00, P 2.00, M 10.00 (`sum_of_legs`): 10.00.
   - c. must not: "SARON+475 (Includes 5.46% PIK)", T 4.75, P 5.46, M 4.75: unresolved, `pik_above_printed_total`.
   - d. must not: "STIBOR+475 (Inlcudes 5.00% PIK)", `cash_leg_only`, M 4.75 = T: unresolved,
     `printed_total_not_read`.
   - e. must not: T 555, P 2.93, M 8.48: unresolved, `printed_total_differs`.
   - f. must not: a fund that does not declare the action (Ares row with spread and PIK, spread normalised): no row.
   - g. must not: an equity row with spread and PIK in a declaring fund: unresolved, `not_debt`.
6. **Pytest** `test_nothing_reads_the_class_value_models_yet` and `test_class_value_models_are_on_the_corrected_side`:
   check whether a new ancestor of `int_field_classed` passes; the readers' set does not change. Not run here.
7. **MODEL_MAP**: `scripts/model_map.py`, then `--check`.
8. **Build, selective**: `int_spread_printed_total+` and `int_field_classed+` with unit tests; `cmp_rate` reads
   `int_field_corrected` and does not see the change (as for R2a, R2b).

Predicted counts after the build (`q_s4_unresolved_now.sql`, `q_s4_a_predict.sql`):

| Measure | Today | After A | After A and the text rules (predicted) |
|---|---|---|---|
| spread unresolved (values) | 2,125 | 1,937 | 1,623 |
| spread with a value, Blue Owl | | +164 | +308 |
| spread with a value, Apollo | | +24 | +194 |
| positions with any unresolved field | 2,471 | 2,283 (inferred: the 188 have no other unresolved field, since their rate is absent) | 1,969 (inferred) |

### A.8 Side check: the other three funds (`q_s4_a_other_funds.sql`)

Published positions with a spread value and a PIK rate: Ares 1,480, BCRED 918, HPS 725 (plus Blue Owl 221, Apollo 1).
Wherever the read holds a printed total, it equals the published spread; no row has a printed total equal to spread +
PIK. Not checked: whether Ares's 1,476 `cash_leg_only` rows (a margin read, no PIK leg read, a PIK tag present) print
the PIK inside the margin or apart. That is outside this rule.

## Part B. The reason list for what stays unresolved

### B.1 What is unresolved today (`q_s4_unresolved_now.sql`)

| Field | Values | Reason given today |
|---|---|---|
| interest_rate (and interest_rate_kind, the same rows) | 1,409 | `text_not_read` 1,408, `values_differ` 1 |
| interest_rate_cash | 1,412 | `text_not_read` 1,408, `pik_printed_not_tagged` 3, `values_differ` 1 |
| spread | 2,125 | `text_not_read` |
| industry_text and industry_filled | 30 each | status `no_heading_at_level` |
| maturity_date | 7 | `printed_date_out_of_range` |
| nonaccrual_status | 1 | status `unknown`, `unresolved_marker` |
| principal_amount_usd and principal_fx_rate | 1 each | `no_fx_rate` |
| All | 6,425 | on 2,471 positions |

The counts in the brief (1,409; 1,412; 2,125; 30; 7; 1; 1) are reproduced.

### B.2 The facts the reasons test

All are computed from the warehouse's own tables, per row (a position) or per filing. None reads production.

| Fact | Plain meaning | Where it comes from |
|---|---|---|
| population | "spread and PIK" (both tags above zero), "PIK only" (a PIK rate, no spread tag), other | corrected values |
| pending_rule | an unsigned class candidate rule on this position and field, and its key | `int_class_value_candidate` minus `class_value_rule_signed` |
| r2b_applied | the signed R2b rule set this position's spread | `int_field_classed` |
| coupon_reading | the fund reads a PIK-only row as a whole coupon | `stg_reading_rule` `pik_only_is_coupon` |
| placed | the position sits on exactly one printed row | `int_page_position` `one_row` |
| rate_column_present | the row's table has a column a `rate_column` rule names | `int_page_column`, `int_page_schedule`, `int_text_rate_rule` |
| rate_header_present | the row's table has a header naming a rate, spread, coupon, margin or interest | `int_page_column` header text |
| rate_cell_blank | nothing, or only "N/A", dashes or "%", in the row's ruled rate columns | `int_text_cell` (it keeps non-empty cells only) |
| number_without_rule | a number in the row's rate cells that no reading rule reads | `int_text_rate_read_cell` status `no_role_rule` |
| reference_rate, printed total, all-in, PIK margin | what the printed-rate read holds | `int_text_rate_read` |

### B.3 The ordered list

A value takes the first reason whose condition holds. Ranks 1 to 6 are the reasons the readers already give; they
apply only to rows with that reason today. Ranks 10 to 80 split `text_not_read`. Kinds: `owner` = waits for a
signature on an existing rule; `fix_only` = the value is on the page and was not read, or the build has not finished
its job; `disposable` = the filing gives no value and that can be shown. "Citation" means the spec's condition: a
disposition only with a page citation showing the filer printed it so.

| Rank | Id | Fields | Kind | Holds when (in words) | Next |
|---|---|---|---|---|---|
| 1 | `values_differ` | rate, cash leg | disposable, citation | the tag and the printed number disagree (existing) | agent |
| 2 | `pik_printed_not_tagged` | cash leg | fix_only | the page prints a PIK part the tags do not carry (existing) | agent |
| 3 | `no_fx_rate` | dollar principal, FX rate | fix_only | no exchange rate for the principal's currency (existing) | agent |
| 4 | `printed_date_out_of_range` | maturity | disposable, citation | the printed date is outside 1950 to 2098 (existing) | owner ruling on the page |
| 5 | `unresolved_marker` | non-accrual | fix_only | a footnote marker on the row resolves to no footnote or several (existing) | agent |
| 6 | `no_heading_at_level` | industry | fix_only | no industry heading where the fund's rule looks (existing) | agent |
| 10 | `owner_rule_pending` (key) | rate, cash leg, rate kind | owner | an unsigned candidate rule (R3a, R3b, R2a_unsure_basis) would set this value | owner |
| 20 | `pik_only_no_margin` | spread | disposable (better built, B.6) | PIK-only row, fund reads PIK-only rows as a coupon, and the page prints no reference rate on the row: there is no margin | agent |
| 30 | `spread_total_rule` | spread | fix_only | Part A decides it: spread and PIK row, both legs read, the printed total equals T or T+P, PIK not above it | build Part A |
| 33 | `pik_above_printed_total` | spread | disposable, citation | spread and PIK row, the printed total is read and the PIK is larger than it, or the reader held the cash part as negative | owner ruling on the page |
| 34 | `printed_total_differs` | spread | fix_only | spread and PIK row, both legs read, the total is neither T nor T+P | agent |
| 40 | `printed_number_no_rule` | any rate field | fix_only | a number printed in the row's rate column has no reading rule (input: that number) | text rule work |
| 50 | `margin_reading_no_all_in` | rate, cash leg, rate kind | disposable (better absent, B.6) | R2b set the spread (reference rate plus a PIK margin) and the page prints no all-in rate on the row | agent, then Part C |
| 60 | `read_input_unused` (input) | any rate field | fix_only | the printed-rate read holds an input no rule uses: an all-in rate; a margin; a reference rate with a PIK margin | rule work |
| 70 | `nothing_printed_in_rate_column` | any rate field | disposable | placed; the table has a ruled rate column; the row's cells there are blank or N/A | owner ruling on a page sample |
| 71 | `no_rate_column` | any rate field | disposable | placed; the table has headers and none is a ruled rate column or names a rate | owner ruling on a page sample |
| 72 | `rate_header_no_rule` | any rate field | fix_only | a header names a rate but no `rate_column` rule covers it | text rule work |
| 80 | `not_placed` | any rate field | fix_only | the position is not on one printed row, so the page cannot be checked | agent |
| 99 | `unexplained` | any | fix_only | none of the above | agent |

Not in the list: `equity_no_rate` (owner, dropped after S0) and `undrawn_no_rate` (no unresolved value is undrawn
today; undrawn rows are in Part C's exclusions, where the rate is absent, not unresolved).

### B.4 Counts per reason (`q_s4_b_reasons.sql`, `q_s4_b_reason_totals.sql`, `q_s4_b_other_fields.sql`)

Positions are distinct positions in that reason; one position can sit in two reasons (for example R3a for its rate and
`pik_only_no_margin` for its spread). Values include `interest_rate_kind` beside `interest_rate`.

| Rank | Id | Values | Positions | Ares | BCRED | Blue Owl | Apollo | HPS | Latest positions | Latest FV, USD m |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | values_differ | 3 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | - |
| 2 | pik_printed_not_tagged | 3 | 3 | 0 | 0 | 0 | 3 | 0 | 0 | - |
| 3 | no_fx_rate | 2 | 1 | 0 | 0 | 0 | 1 | 0 | 0 | - |
| 4 | printed_date_out_of_range | 7 | 7 | 4 | 3 | 0 | 0 | 0 | 1 | 3.5 |
| 5 | unresolved_marker | 1 | 1 | 0 | 0 | 0 | 0 | 1 | 0 | - |
| 6 | no_heading_at_level | 60 | 30 | 10 | 0 | 0 | 20 | 0 | 2 | 491.1 |
| 10 | owner_rule_pending | 3,183 | 1,061 | 910 | 0 | 133 | 0 | 18 | 73 | 2,596.3 |
| 20 | pik_only_no_margin | 1,548 | 1,548 | 1,201 | 0 | 208 | 59 | 80 | 104 | 3,759.9 |
| 30 | spread_total_rule | 188 | 188 | 0 | 0 | 164 | 24 | 0 | 23 | 2,326.8 |
| 33 | pik_above_printed_total | 6 | 6 | 0 | 0 | 0 | 6 | 0 | 0 | - |
| 34 | printed_total_differs | 0 | 0 | | | | | | | |
| 40 | printed_number_no_rule | 351 | 342 | 0 | 0 | 151 | 191 | 0 | 23 | 1,304.6 |
| 50 | margin_reading_no_all_in | 909 | 303 | 0 | 0 | 215 | 0 | 88 | 26 | 578.4 |
| 60 | read_input_unused | 148 | 37 | 0 | 0 | 37 | 0 | 0 | 3 | 36.9 |
| 70, 71, 72 | nothing printed, no rate column, header without rule | 0 | 0 | | | | | | | |
| 80 | not_placed | 16 | 4 | 0 | 0 | 0 | 4 | 0 | 0 | - |
| 99 | **unexplained** | **0** | **0** | | | | | | | |
| | All | 6,425 | 2,471 distinct | | | | | | | |

`owner_rule_pending` by key (`q_s4_b_examples.sql`; latest matches `docs/c9_owner_sign_off.md`):

| Key | Positions | Ares | Blue Owl | HPS | Latest positions | Latest FV, USD m | State |
|---|---|---|---|---|---|---|---|
| R3a | 834 | 716 | 118 | 0 | 60 | 2,470.2 | deferred to slice 8 (owner, 2026-12-14) |
| R3b | 214 | 181 | 15 | 18 | 12 | 103.9 | not signed; recommendation "do not sign, wait for R3a" |
| R2a_unsure_basis | 13 | 13 | 0 | 0 | 1 | 22.2 | not signed |

One example per reason (the latest row of the group; `q_s4_b_examples.sql`, `q_s4_b_other_fields.sql`):

| Id | Example (fund, date, issuer, instrument) | Printed rate text | Tags and read |
|---|---|---|---|
| values_differ | Ares, 2025-06-30, Adonis Bidco Inc., first lien senior secured loan | "9.80% \| SOFR (Q) \| 5.50%" | spread 5.50, PIK 3.00, all-in read 9.80 |
| pik_printed_not_tagged | Apollo, 2025-09-30, ERC Topco Holdings, LLC, first lien term loan | "3.00% PIK" | no PIK tag |
| no_fx_rate | Apollo, 2024-06-30, Delivery Hero Finco Germany GmbH, first lien term loan | | principal currency tagged KPW (North Korean won); fair value 141.66m. Likely a wrong currency tag, not a missing rate (inferred) |
| printed_date_out_of_range | BCRED, 2026-06-30, Sixth Street CLO XXII, Ltd., subordinated notes; Ares McLaren warrants | "4/22/2125"; "8/2100" | from `docs/s1_maturity_design.md` 4.4 |
| unresolved_marker | HPS, 2023-09-30, SLF V AD1 Holdings, LLC | | |
| no_heading_at_level | Apollo, 2026-09-30, Goldman Sachs Financial Square Government Fund Institutional (fair value 291.69m) | | a money market fund, no industry heading |
| owner_rule_pending R3a | Ares, 2026-09-30, Modigent, LLC and OMERS PMC Investment Holdings LLC, preferred units | "14.00% PIK" | PIK 14.00, no reference rate, all-in read 14.00 |
| owner_rule_pending R3b | Ares, 2026-09-30, LJP Purchaser, Inc. and LJP Topco, LP, Class A units | "8.00% PIK" | PIK 8.00 |
| owner_rule_pending R2a_unsure_basis | Ares, 2026-09-30, CFC Funding LLC, loan instrument units | "9.75% PIK" | PIK 9.75 |
| pik_only_no_margin | Apollo, 2026-09-30, Cascade Intermediate II, Inc., first lien term loan | "13.00% PIK" | PIK 13.00, reference rate not printed |
| spread_total_rule | Blue Owl, 2026-09-30, CoolSys, Inc., first lien senior secured loan | "S+ \| 2.50% \| 3.50%" | T 2.50, P 3.50, total read 6.00 |
| pik_above_printed_total | Apollo, 2025-03-31, Yellow Castle AB, first lien term loan | "SARON+475 (Includes 5.46% PIK)" | T 4.75, P 5.46 |
| printed_number_no_rule | Apollo, 2026-09-30, Elements Finco Limited, first lien term loan | "SONIA+300 Cash plus 2.25% PIK, 0.00% Floor" | T 3.00, P 2.25; "300" has no rule |
| margin_reading_no_all_in | Blue Owl, 2026-09-30, Hg Saturn Luchaco Limited, unsecured facility | "SA+ \| 8.25%" | reference rate SONIA, spread 8.25 from R2b, no all-in printed |
| read_input_unused | Blue Owl, 2024-12-31, Zoro TopCo, Inc., Series A Preferred Equity | "S+ 9.50% PIK" | reference rate SOFR and PIK margin 9.50 read; R2b is for debt only, R3 for coupons only |
| not_placed | Apollo, 2025-09-30, Material Holdings, LLC, first lien term loan | none | PIK 10.43; the fair value is on no single printed row |

### B.5 The headline

**`unexplained` = 0 values on today's build.** Read that with care: the list was written against these rows. The
measure of the list is whether `unexplained` stays near zero on the next quarter and after rule changes. Ranks 70 to 72
hold no unresolved value today; they are there for Part C, which uses the same facts.

### B.6 What the counts show beyond the list

- **Signing R2a left the spread unresolved on all 487 positions it decided** (`q_s4_b_coupon_spread.sql`: Ares 291, Blue
  Owl 75, Apollo 59, HPS 62). The coupon reading says a PIK-only coupon has no margin (`action_field.csv`,
  `pik_only_is_coupon,spread`). On the other 1,061 (R3a, R3b, R2a_unsure_basis), the spread has no margin whatever the
  owner rules on the rate: no reference rate is printed either way. Recommendation: a build step sets the spread
  `absent` on a PIK-only row with no printed reference rate (reason `pik_only_no_margin`), in place of a disposable
  group. It changes a status, not a value. Must-not row: a PIK-only row with a printed reference rate (R2b's ground).
  Whether this needs a signature: it rests on no class judgement, so by the reasoning of A.6 it does not; the owner
  decides.
- **The 303 margin-reading rows (rank 50) are the same case as Part C's 11,675**: a reference rate and a margin, no
  all-in rate printed. There the rate is `absent`; here it is `unresolved`. Recommendation: the same status for both
  (`absent`), and one validated group in Part C.
- **The 37 Blue Owl floating preferred rows (rank 60)** are `docs/c9_owner_sign_off.md`'s "not reached by R3". No
  candidate covers them. Taking the PIK margin as the spread there would be a class-dependent rule (R2b widened to
  preferred), so it would need writing and signing. Listed as `fix_only` until the owner says whether to write it.
- **The 342 of rank 40** are the Part A shapes not yet read (A.5) and 3 Apollo PIK-only rows printing a reference rate
  ("S+610 Cash (includes 5.97% PIK)"; Apollo declares only the coupon reading).

### B.7 For the owner to approve

The list in B.3 (ranks, conditions, kinds) and the two recommendations of B.6. A reason is code; nothing here is
built.

## Part C. Absent rates and absent spreads on drawn loans

### C.1 Scope (`q_s4_c_classes.sql`)

27,027 published positions have no all-in rate and status `absent` (re-measured; same as S0).

- **Loan**: `asset_category` = `LOAN` (`int_class_corrected`, the production-schema class the observation table
  carries).
- **Drawn**: fair value above zero and cost zero or above (or no cost). A loan with a fair value above zero is in scope
  even when a footnote reads it as having an unfunded part (2,661 such rows: a partly drawn line).
- **Excluded, and why:** equity, fund, cash and other classes, 7,475 (no rate is expected as a loan's coupon; R3
  settles the preferred question separately); loans with fair value at or below zero or a negative cost, 6,391
  (undrawn commitments: nothing is lent, so no rate accrues).
- **In scope: 13,161** drawn loans.

### C.2 Groups: absent all-in rate (`q_s4_c_rate_groups.sql`, `q_s4_c_rate_examples.sql`)

First that holds. "All-in column" = a column a `rate_column` rule says holds an all-in rate (`column_holds`
`all_in_rate`).

| Group | Condition | Kind | Ares | BCRED | Blue Owl | Apollo | HPS | All | Latest positions | Latest FV, USD m |
|---|---|---|---|---|---|---|---|---|---|---|
| C1 | the read holds a printed all-in rate; the field is empty | fix_only | 279 | 74 | 35 | 20 | 5 | 413 | 35 | 949.4 |
| C1b | the all-in column prints text on the row; the read holds no all-in | fix_only | 0 | 128 | 0 | 0 | 0 | 128 | 23 | 905.1 |
| C2a | a spread is published; the table has an all-in column; this row's cell is blank | disposable | 0 | 0 | 0 | 0 | 68 | 68 | 3 | 79.3 |
| C2b | a spread is published; no all-in column in the table, ruled or by header | disposable | 0 | 0 | 5,908 | 5,767 | 0 | 11,675 | 905 | 51,426.0 |
| C3a | no spread; every ruled rate column of the row is blank | disposable | 313 | 0 | 0 | 0 | 18 | 331 | 33 | 427.5 |
| C3b | no spread; something is printed in the rate columns | fix_only | 0 | 0 | 0 | 8 | 0 | 8 | 0 | - |
| C4 | the spread is itself unresolved (Part A or B covers the row) | - | 0 | 0 | 311 | 217 | 0 | 528 | 46 | 3,631.3 |
| C9 | not placed on one printed row | fix_only | 4 | 0 | 0 | 6 | 0 | 10 | 0 | - |
| | All | | 596 | 202 | 6,254 | 6,018 | 91 | 13,161 | | |

Examples (latest row of the largest shape):

| Group | Example | Printed |
|---|---|---|
| C1 | Ares, 2026-09-30, Visual Edge Technology, Inc., first lien senior secured loan | "16.22% PIK \| SOFR (Q) \| 12.00%": all-in 16.22 printed and read; spread 12.00 published; no rate tag |
| C1 | BCRED, 2026-06-30, WHCG Purchaser III, Inc. | "10.00% \| 10.00% PIK" |
| C1b | BCRED, 2026-06-30, Diligent Corp. | "SOFR + 8.42% \| 12.09% PIK" (106 rows of this shape, 22 with E +) |
| C2a | HPS, 2026-06-30, Foundation Automotive US Corp | "SF + 7.75%"; the Interest Rate column blank |
| C2b | Blue Owl, 2026-09-30, Plusgrade Inc., first lien senior secured loan | "S+ \| 5.00%" |
| C2b | Apollo, 2026-09-30, Thg Acquisition, LLC, first lien revolver | "S+475, 0.75% Floor" in the column headed "Interest Rate", which a rule reads as rate terms |
| C3a | Ares, 2026-09-30, Flinn Scientific, Inc. and WCI-Quantum Holdings, Inc., first lien senior secured loan | nothing |
| C3a | HPS, 2026-06-30, Dryden 108 CLO Ltd, subordinated note | nothing |
| C3b | Apollo, 2026-06-30, Evergreen IX Borrower 2023, LLC, first lien term loan | "S+475, 0.75% Floor" (5 rows; a margin printed, spread absent); "Variable" (2); "12.50% (includes 6.25% PIK)" (1) |

Of C3a, 310 are Ares loans on non-accrual (`q_s4_c_blank_profile.sql`): Ares leaves the coupon blank on a non-accrual
loan. The other 3 Ares rows are accruing (Axiomatic, LLC first lien notes and two more); the 18 HPS rows are CLO
subordinated notes, accruing.

### C.3 Groups: absent spread on drawn loans (`q_s4_c_spread_groups.sql`)

Drawn loans whose spread is `absent` (not unresolved): 1,115. Most are fixed-rate loans.

| Group | Condition | Kind | Ares | BCRED | Blue Owl | Apollo | HPS | All | Latest positions | Latest FV, USD m |
|---|---|---|---|---|---|---|---|---|---|---|
| D1 | the read holds a printed margin; the field is empty | fix_only | 3 | 0 | 0 | 15 | 4 | 22 | 0 | - |
| D2 | a reference rate is read or a code printed; no margin read | fix_only | 0 | 0 | 0 | 0 | 0 | 0 | | |
| D3 | no code printed; an all-in rate is published or read (a fixed-rate loan) | out of scope | 309 | 2 | 0 | 319 | 119 | 749 | 73 | 2,049.9 |
| D4 | every ruled rate column blank, on non-accrual | disposable | 310 | 0 | 0 | 0 | 0 | 310 | 32 | 426.1 |
| D4 | every ruled rate column blank, accruing | disposable | 3 | 0 | 0 | 0 | 18 | 21 | 1 | 1.4 |
| D5 | other text printed ("Variable") | fix_only | 0 | 0 | 0 | 2 | 0 | 2 | 0 | - |
| D9 | not placed | fix_only | 5 | 0 | 0 | 6 | 0 | 11 | 0 | - |

So the "drawn floating loan with no spread" question is small: 22 rows print a margin the field does not take, 2
print "Variable", and the blank rows are the same rows as C3a. Blue Owl has none. A floating loan is recognised here
only by a printed reference rate code; a floating loan that prints neither code nor margin would sit in D4.

### C.4 Does each filing have a rate column (`q_s4_c_filing_columns.sql`)

| Fund | Filings | With a ruled rate column | With a ruled all-in column | With a header naming an interest rate or coupon that no rule covers |
|---|---|---|---|---|
| Ares | 17 | 17 | 17 | 0 |
| BCRED | 16 | 16 | 16 | 0 |
| Blue Owl | 15 | 15 | 0 | 0 |
| Apollo | 15 | 15 | 0 | 0 |
| HPS | 14 | 14 | 14 | 0 |

The rate columns the rules name (`q_s4_column_holds.sql`): Ares "Coupon", "Reference", "Spread"; BCRED "Interest Rate"
(all-in) and "Reference Rate and Spread"; Blue Owl "Ref. Rate", "Cash", "PIK", "Interest" (rate terms); Apollo "Interest
Rate" (rate terms only: "S+475, 0.75% Floor"); HPS "Interest Rate" (all-in) and "Reference Rate and Spread".

### C.5 Validating "the filing gives no rate" against the page

Owner ruling: a group that says nothing is printed is itself a ledger item, validated before it closes.

| Group | The claim | Evidence the page layer already holds | Evidence still missing | Risk |
|---|---|---|---|---|
| C2b (11,675) | the filing prints no all-in rate for these loans | every schedule table's headers (`int_page_column`); every ruled column and what it holds; no header in any of the 30 filings names an interest rate or coupon outside a rule; the row prints a reference rate and margin, read | a check that the rate-terms column ("Interest Rate" at Apollo) never holds a lone all-in number on these rows; a check of non-schedule text (footnotes) is out of reach | a header the page layer misses (a table with no header line is given no columns at all) makes "no column" hold wrongly. All 30 filings have headed tables; tables without a header inside a filing were not counted |
| C2a (68) | the all-in column exists and this row's cell is blank | ruled all-in column in the table; no non-empty cell on the row in it (`int_text_cell`, `int_page_cell_column`) | none for the cell; a page sample | a cell the page layer drops (an image, hidden text) |
| C3a, D4 (331) | nothing is printed in any rate column | as C2a, over every ruled rate column; 310 are on non-accrual, which is how Ares prints a loan that pays nothing | for the 21 accruing rows, a reason they print no coupon (CLO subordinated notes earn a residual, not a coupon: inferred, not read) | as C2a |

**Wrapped lines checked** (`q_s4_c_neighbours.sql`): for the 313 Ares and 18 HPS blank rows, and the 68 HPS C2a rows,
no row directly above or below that is not itself a position prints anything in a ruled rate column (0 of 399). So the
terms are not on a wrapped line the page layer fails to attach. Rows above or below that are positions of their own
print rates normally.

**How a validated group would be recorded** (spec 2.3 item 4): each group is a reason with a condition on the facts
above (for C2b: "no all-in column in the filing" and "a reference rate and a margin read on the row"). The owner rules
once on the group, on a page sample (three rows per fund and group, chosen by a fixed rule), and the ruling is a
disposition on the reason. It covers every row that meets the condition, including next quarter's. A row that starts
to print an all-in rate, or whose filing gains an all-in column, leaves the group and opens under its new reason (C1
or C1b). The fix-only groups (C1, C1b, C3b, D1, D5, C9) close only when the value is read.

The fix-only groups are where the work is: C1 (413) needs a rule that takes the printed all-in where no rate is
tagged; C1b (128) needs a reading rule for "#% PIK" in BCRED's all-in column; D1 (22) needs the printed margin taken
where no spread is tagged.

Side note, not a rule: production's values were not read for this part. A comparison of these groups with
production's rates belongs to the row-level cross-check after slice 9 (spec 2.12).

## Contradictions with the plan and the S0 baseline

1. **S0 1.5 grouped BCRED's 128 as "spread given, no all-in rate printed".** They print an all-in rate in the all-in
   column ("SOFR + 8.42% | 12.09% PIK"); the read does not hold it. They are fix-only (C1b), not a "no rate" claim.
   S0's 11,871 is 11,675 plus BCRED 128 plus HPS 68.
2. **S0 1.5's 877 "no spread, nothing printed" are not all blank.** Blue Owl 311 and Apollo 217 print a margin; their
   spread is unresolved (Part A and B), so the S0 query, which tested `spread is not null`, put them there. The blank
   rows are Ares 313 and HPS 18.
3. **S0 1.4 code e "nothing printed on the row" (353)** were the HPS, Blue Owl and Apollo PIK-only rows; they print a
   PIK coupon ("13.13% PIK"). They are `pik_only_no_margin` here, not "nothing printed".
4. **Plan, owner rulings after S0**: "a new rule is needed only for the `spread_with_pik` rows (533) and the PIK-only
   rows no candidate reaches (about 347)". Re-measured, the 347 are: 303 margin-reading rows that R2b already decided
   (their spread has a value; their rate is the open question, B.6), 37 floating preferred (rank 60), 3 Apollo rows
   with a reference rate (rank 40), 4 not placed. Only the 37 and the 3 need a new rule.
5. **R2a's signature did not settle the spread** of its 487 positions (B.6). Neither the plan nor `HANDOFF.md` says so.

## What this note does not show, and what was not verified

- That any value is right. A reason says why a value is missing, not that a value present is correct.
- Part A's 314 are predicted with a regex in a query, not read by a reader. The reading rules may be refused or may
  read differently.
- Whether `pytests/test_text_models_no_production.py` accepts a new model between `int_text_rate_read` and
  `int_field_classed` (A.7 item 6). Read in code, not run.
- The 21 accruing blank rows (C3a, D4) and the 7 Blue Owl "12.00% (6.00% PIK)" rows: the meaning is inferred.
- The KPW principal: that it is a wrong currency tag is inferred from the code alone.
- Facts are what our reader saw. A missed header, a cell the page layer drops, or a column zoned wrongly makes a
  "nothing printed" or "no column" fact hold wrongly. The neighbour check covers wrapped lines only.
- No dbt run, no pytest, no comparison with production, no page read by a person.

## Query files

All in `scripts/slice6/`, read-only:

| File | What it measures |
|---|---|
| `q_s4_columns.sql` | columns of the models read |
| `q_s4_latest_dates.sql` | each fund's latest date, positions and fair value |
| `q_s4_reading_rules.sql` | rate readings each fund declares |
| `q_s4_unresolved_now.sql` | unresolved values per field, status, reason, fund |
| `q_s4_unresolved_action.sql` | unresolved rate values by action and pending candidate |
| `q_s4_a_population.sql`, `q_s4_a_other.sql` | Part A population; the 11 rows whose PIK comes from a correction |
| `q_s4_a_text_holds.sql`, `q_s4_a_shapes.sql`, `q_s4_a_cell_status.sql` | what the page prints and the read holds |
| `q_s4_a_predict.sql` | Part A decisions, read and predicted |
| `q_s4_a_other_funds.sql` | side check on the three other funds |
| `q_s4_b_reasons.sql`, `q_s4_b_examples.sql`, `q_s4_b_reason_totals.sql` | Part B reason assignment, examples, totals (keep the three in step) |
| `q_s4_b_other_fields.sql` | the non-rate unresolved values |
| `q_s4_b_coupon_spread.sql` | what decides the rate on PIK-only rows with an unresolved spread |
| `q_s4_c_classes.sql` | Part C scope |
| `q_s4_c_rate_groups.sql`, `q_s4_c_rate_examples.sql` | absent all-in groups and examples |
| `q_s4_c_spread_groups.sql` | absent spread groups |
| `q_s4_c_filing_columns.sql`, `q_s4_column_holds.sql` | rate columns per filing and per rule |
| `q_s4_c_neighbours.sql`, `q_s4_c_blank_profile.sql` | wrapped-line check and profile of the blank rows |
