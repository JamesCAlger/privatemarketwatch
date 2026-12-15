# S10a: items from earlier slices still waiting on the owner

Written 2026-12-14 for plan task S10a (`2026-12-11-slice-6-plan.md`). The full list is `s10a_owner_items.csv`, one row per item
with its source, what a yes and a no change, and where it was answered. This page is the short version, for ruling in one sitting.

How it was made: the documents were read; nothing was run. Every count is quoted from the document named in the CSV. No count
was computed here. An item is "answered" only where a later ruling is cited. Where no later ruling was found but the item may
have been overtaken, it is "unclear".

Words used:
- **Pending-rule finding**: a ledger item that lists the positions an unsigned class rule would change
  (`int_owner_rule_pending_finding`). It is the only owner-item source in the ledger today.
- **Comparison cause** (`owner_review|...`): a difference from production parked for the owner. By your ruling no ledger rule
  compares with production, so these stay outside the ledger.
- **Controller ruling**: a decision an agent made during a slice and listed "with the cost if wrong" for you to confirm.

## 1. Count

139 items.

| State | Items | Meaning |
|---|---:|---|
| open | 49 | still waiting on you |
| unclear | 31 | no later ruling found, but possibly overtaken |
| decided, scheduled | 26 | you placed it in a later slice (spec 1.1 and others) |
| answered | 33 | a later ruling is cited |

| Kind | All | Open | Unclear |
|---|---:|---:|---:|
| Signature on a built rule | 12 | 9 | 1 |
| Question of definition | 36 | 16 | 4 |
| Ruling on specific rows | 30 | 13 | 5 |
| Check or exemption proposal | 17 | 8 | 5 |
| Scheduling decision | 24 | 2 | 0 |
| Confirming an agent's rulings | 20 | 1 | 16 |

In the ledger today: the 9 rule keys with candidates (R1a, R1b, R1c, R1d, R1d_unsure_basis, R2a_unsure_basis, R3a, R3b, R4)
and a few items that sit inside other findings (block, total-row, unresolved-value). Everything else in this list is not in the
ledger.

## 2. Open items, largest first

Ordered by the count the source gives. Units differ (positions, rows, issuers), so the order is rough. Several items overlap: the
107 and 59 comparison rows are largely the same positions as R1.

| # | Item (CSV id) | Behind it | Yes changes | No changes |
|---|---|---|---|---|
| 1 | Confirm slice I agent rulings (`h_I_controller_rulings`) | 17,062 positions rest on a case-folded name match (one of the rulings) | rulings stand | each reverts |
| 2 | Copy production's company-name fallbacks for sector (`h_I_7_name_fallbacks`) | 15,076 positions | sector reaches most of them | exact name only |
| 3 | Accept sector drafts from case-folded cache rows (`h_I_5_casefold`) | 3,772 positions, 28 texts | drafts stand | re-made from another source |
| 4 | Do unfunded-commitment and zero-value lines belong in the position set (`h_s2_1_commitment_zero_lines`) | Blue Owl 2,271 kept by your 2026-11-26 ruling; 34 Ares undrawn revolvers and 7 equity lines still open | lines leave or stay; totals move | as today |
| 5 | Value-size rules: keep, narrow or retire; replace the "is a loan" stand-in with the class (`h_s3_6_value_size_rules`) | HPS 539 + 126 rows in one filing, plus band-mode rows in all five | rules narrowed; comparison rows settle | rules run as written |
| 6 | Read the class freshness list (`h_C_7_freshness`) | 499 rows | stale side named | listing stays |
| 7 | Read the class vocabulary sheet (`h_C_4_vocabulary`) | 459 lines, 21 unsure | lines confirmed or changed | agent mapping stands |
| 8 | New change kind for HPS's 2025-12-31 switch to GICS (`h_I_10_list_remapping`) | 269 issuer rows | new kind | shown as issuer changes |
| 9 | Sign R4: empty the principal on BCRED CLO equity (`c9_R4`) | 259 positions; latest 48, 263.1m | 259 principals empty, 245 of them ones production keeps | stay published |
| 10 | R3b: PIK rate as all-in on common, unit and fund rows (`c9_R3b`) | 214 positions; latest 12, 103.9m | all-in = PIK, cash 0 | unchanged |
| 11 | Sign R1d: empty other equity/fund principals (`c9_R1d`) | 115 positions; latest Blue Owl 1,611.6m | principals empty; cost kept | stay published |
| 12 | Equity principals holding a unit count (`cmp_owner_review_unverified_unit_count_read_as_principal`) | 107 + 107 rows | empty them (your D17), via R1 | stay |
| 13 | Label fallback may give a type the page does not state (`h_C_8_label_fallback_type`) | 84 types | kept | those types empty |
| 14 | Share count moved to principal where production kept shares (`cmp_owner_review_par_tagged_loan_test_stand_in`) | 59 principal rows, 34 shares | settled with item 5 and R1b/R1c | stay parked |
| 15 | Sign R1b: empty principal on preferred with a rate (`c9_R1b`) | 52 positions | principals empty | stay |
| 16 | Apollo 51 issuer moves at 2025-03-31 (`h_I_8_apollo_issuer_moves`) | 51 issuers | cause found | listed |
| 17 | Six production rules need no warehouse check (`s0_not_needed_rules`) | 38 production findings, 1 open | marked not needed | ported |
| 18 | Sign R1a: principal equal to the share count (`c9_R1a`) | 34 positions | principals empty | count stays in a dollar column |
| 19 | HPS JV commitment lines printed twice: keep or drop (`h_s2_2_hps_jv_commitment_fv`) | 24 lines | decided | flag stays |
| 20 | Loan rows with "N/A" or no maturity cell: absent or unresolved (`s1_na_loan_rows`) | 23 rows | they enter the ledger | absent, as built |
| 21 | Sign R1c (`c9_R1c`) | 18 positions, incl. 187.5m HPS | principals empty | stay |
| 22 | Exclude the 18 Ares fund-vehicle certificates before R1c/R1d (`c9_R1_ares_fund_vehicle`) | 18 positions, one at 1,152.8m | taken out of R1 | a real 1.15bn principal could be emptied |
| 23 | BCRED "Blocker Note" published as equity, type bond or note (`h_C_9c_blocker_note`) | 14 positions | accepted | changed |
| 24 | Shares taken from the principal tag (`cmp_owner_review_units_tagged_equity_test_stand_in`) | 14 rows | settled | parked |
| 25 | Sign R2a for the unsure-basis rows (`c9_R2a_unsure_basis`) | 13 positions; 22.2m | all-in = PIK, cash 0 | no rate |
| 26 | Ares section closed by a company subtotal (`h_I_9_ares_section_close`) | 9 positions | totals rule fixed | no industry |
| 27 | Apollo "x% Cash plus y% PIK": is "Cash" the cash leg or the all-in? (`s6_apollo_cash_or_all_in`) | 5 pairs | reading rule written | stay findings |
| 28 | Roll-up sending structured_unspecified to LOAN (`h_C_9a_structured_unspecified`) | 5 corrections | kept | changed |
| 29 | Label and member disagree in 5 tied blocks (`h_I_13_label_member_differ`) | 5 blocks | grade withheld | stays checked |
| 30 | Rule for 3 Apollo PIK-only rows with a reference rate (`c9_R2_not_reached_apollo3`) | 3 positions | rule written | stay fix-only |
| 31 | Three class vocabulary leads (`h_C_6_vocabulary_leads`) | 3 lines | judged | listed |
| 32 | Check for a reworded non-accrual sentence (`f_H13`) | 3 wordings | count check added | silent loss possible |
| 33 | Apollo PPL Equity: "Equity Unit" or "Preferred" (`h_L_ppl_equity`) | 2 positions | label wins | page stays |
| 34 | Blue Owl "SR + 0.0725": close with a citation (`s6_blue_owl_scale_misprint`) | 2 positions | closed | fix-only stays |
| 35 | Apollo non-accrual share off by 0.08 and 0.10 at cost (`f_H5`) | 2 filings | chased | left |
| 36 | Sign R1d_unsure_basis (`c9_R1d_unsure_basis`) | 1 position, 48.8m | emptied | unchanged |
| 37 | HPS ONE Group warrant read two ways (`h_C_9b_one_group_warrant`) | 1 issuer | accepted | changed |
| 38 | Apollo row 559 total on a loan's context (`h_rd_3_apollo_row_559`) | 1 row, in the ledger | left as finding | n/a |
| 39 | Blue Owl KABAFUSION row not placed, fund total off by 89 (`h_bo_kabafusion`) | 1 row, in the ledger | row placed | block stays untied |

Open with no count, or a count that is not rows (questions of definition and proposals): see section 4.

Two open items worth reading first, because a later decision depends on them:
- **R3b** (row 10): you said "not signed" on 2026-12-14, but no disposition with a reason is recorded, so its finding stays
  open. Recording "not signed" with the reason closes it.
- **The value-size rules** (row 5): you ruled on 2026-11-23 "keep until the text spec, then review". The text spec has delivered
  the class (slice C, 2026-11-30). No review was found.

## 3. Unclear items (31)

Most (16) are lists of an agent's rulings made during a slice, listed for you to confirm, with no record that you did. The
list as a whole is not a single decision; the CSV gives each list's cost if wrong.

| Group | Items |
|---|---|
| Agent rulings never confirmed as a list | slices 4, 5, R, L, C, totals (`h_*_controller_rulings`); the six T1 decisions T-a to T-f (`tf_Ta_Tf`); slice F calls J1, J2, J5, J7, J9, J10, J11, J13, J15 |
| Probably overtaken, not shown | six Apollo rate tags printed as margins "S+610" (6 rates; `h_s4_apollo_six_margin_tags`); HPS whole-coupon PIK, 44 + 44 rows (`h_s4_hps_whole_coupon`, the inputs it waited for now exist); 7 failed Blue Owl rate corrections (`h_s5_e`); Ares alternate-base-rate note as a legend source (`h_R_ares_note`); 37 HPS refused name cuts (`h_L_7`); 8 Ares names from a correction (`h_L_12`); GICS sheet, 114 rows still unexplained (`h_I_4`); BCRED and Blue Owl non-accrual count check (`f_H4`) |
| Small definition points | 0-candidate `_unsure_basis` keys (the S10a guard must allow them, or it fails); 2 rows production omits (`h_s2_4`); does a tied block upgrade a class grade (`h_T_discussion_q9`); correction-share bar (`ts_6`); global default reading a printed column (`s1_field_rule_comment`); warehouse class fields in the observation table (`s2_class_fields_in_table`); kinds of the S6 checks other than concept-set and X06 (`s6_check_kinds`) |

## 4. Items with no rows, and where each settles

| Item | State | Settles in |
|---|---|---|
| R3a: is a PIK dividend on preferred an all-in rate (834 positions wait on it, and R1b in practice) | scheduled | slice 8 |
| Who may accept a rule without your signature (a written test) | scheduled | slice 7 |
| Which open items a few global rules would clear; promote clean signed rules | scheduled | slice 6 close |
| Schedule-wide and section notes as statuses (`f_H11`, `f_J4`) | open / scheduled | footnote statuses slice |
| Jev and PIK from footnotes (`f_H16`) | scheduled | footnote statuses slice |
| New statuses: non-income-producing, lock-up (`f_new_statuses`) | open | not named in spec 1.1 |
| Non-qualifying share gap, BCRED and HPS (`f_H6`) | open | none named |
| One page per fund read by a person (`f_H15`); 200-row industry sample (`h_I_hand_sample`) | open | none named |
| Class value lists, 16 choices (`h_C_3`) | open | none named |
| GICS seed out of date (`h_I_6`) | open | none named |
| Check for missing not-industry entries (`h_I_11`) | open | none named |
| AGENTS.md lines on HPS and BCRED defects may be stale (`h_T_6`) | open | yours to edit |
| Definition of the reproduction test (`d_reproduction_test`) | open | final comparison |
| Commitment and zero-value lines; HPS JV lines | open | "after reproduction", no slice named |
| Look-through of JVs and fund interests | scheduled | "another time" |

Scheduled by spec 1.1 and the plan (decided, listed once): footnote statuses slice before slice 7; slice 7 page samples for
"nothing printed" groups; rule coverage (cost subtotal, 18 by-name rules, floating-rate preferred rule, 37 positions); slice 8
(derived all-in rate, about 12,050 loans; R3a; PIK terms); slice 9 (identity, lost-value guard, duplicates, `one_*` tests);
final comparison (55 comparison tests, the two ledgers row by row, 79 maturities production leaves empty); fund financials
(7 rules); before widening (40 heaviest nodes, builds by filing); production bridge of 67 corrections before replacing
production; block-agent proposals once the ledger has history; dated layout rules for Apollo and older HPS.

## 5. What this does not cover

- Read in full: the plan, the spec's section 1.1 and the end sections, `c9_owner_sign_off.md`, `slice_f_owner_review.md`, the
  three `owner_review_*.md`, `HANDOFF.md` (all of it), the S0 baseline from 1.4a on, the S0 coverage map, and the owner and
  open sections of the S1 to S6 notes.
- Searched, not read in full: the other `baseline_*.md` files (only lines with "owner", "open" or "question"), `design.md`,
  `text_fields.md`, `text_fields_spec_2026-11-19.md`, `intermediate_spine.md`, the plans dated 2026-11-18 to 2026-12-09, the
  `cmp_*.sql` headers and `dbt_project.yml` comments.
- Not read: the owner sheets as data (`c2_value_lists.md` choices, `c3_class_vocabulary.csv`, `i*_*.csv`, `f2_*`, `fm_*`, `l8_*`,
  `l9_*`), the `.superpowers/sdd/` ledgers, `scratch/` reports (for example `scratch/2026-11-28_owner_q/`), the main checkout.
- Counts are as each document states them, on that document's build and date. The comparison ceilings in `dbt_project.yml` may
  be older than today's build. Nothing was queried.
- Possibly missed: an answer given in a session and recorded only in a file outside `warehouse/docs`; items written only in a
  CSV sheet's own "owner" column.
- A finding cleared or an item answered is not a value shown right.
