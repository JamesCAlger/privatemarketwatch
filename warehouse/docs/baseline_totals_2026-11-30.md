# Totals slice: baseline of 2026-11-30 (measurements, task T0)

Read this first. A tie of sums is consistency, not correctness: a block that ties shows only that the printed rows add up,
not that any row is right. No page was read by a person beyond the rows listed under "Eye check". (M) = measured, (I) =
inference.

Source: the measuring run of 2026-11-30 (read-only, `warehouse/target/warehouse.duckdb`, no dbt run). Its queries now live in
`warehouse/scripts/totals/` with the prefix `q_t0_` (the block queries are self-contained: the measuring run's shared base
text is inside each file). Every query was re-run in task T0 against the same database; the counts below reproduced except
the two listed in "Reproduction in T0". Query paths below are relative to `warehouse/scripts/totals/`.

Run any query from `warehouse/` with
`.venv\Scripts\python.exe scripts\slice5\run_sql_db.py target\warehouse.duckdb scripts\totals\<file>.sql 400`,
only when no dbt is running.

## Reproduction in T0

All counts reproduced except two descriptive counts in measurement 1 (both in the "latest filing" labelled-row list):
- BCRED labelled rows at the latest filing (2026-06-30): the measuring report said 39; `q_t0_1b_kinds.sql` gives 35
  (3 affiliation + 21 class + 8 grand + 3 other_total; `q_t0_4e_roles_on_total_rows.sql` gives the same 35). At 2026-03-31 it
  gives 34. The unlabelled count (162) and the 3 cash-bucket rows reproduce. No block result depends on the 39.
- HPS labelled rows at the latest filing (2026-06-30): the report said 111; the query gives 112. At 2026-03-31 it gives 111.
  The unlabelled count (6) reproduces.
Use 35 (BCRED) and 112 (HPS) as the baseline for the latest filing; the report's figures are kept here only as the record.
No query was edited to match.

Two qualifications on report text (the numbers reproduce, the wording needs care):
- Section 6: "the other three funds tie exactly" is on the sum check's own basis. Apollo at 2026-03-31 and 2026-06-30 differs
  from the filed total by its cash (159.399M; 407.895M) on the raw basis and ties on the ex-cash basis that the check accepts
  through the A04 evidence (`ex_cash_basis` true, `declared` false) (`q_t0_6a_sum_check.sql`).
- Some queries also read the 2026-03-31 filing of Ares, Blue Owl and Apollo (`q_t0_1a`, `q_t0_1b`, `q_t0_1e`, `q_t0_1f`,
  `q_t0_4e`, `q_t0_6a`). The tables in sections 1, 2 and 5 use the latest two filings only, but the Ares 2026-03-31 block at
  row 1523 was seen (section 1). See "Holdout".

## Scope filings (`q_t0_1a_filings.sql`)

Ares 2026-09-30 and 2026-06-30 (66-67 schedule tables, 1 schedule); BCRED 2026-06-30 and 2026-03-31 (80-84 tables, 3
schedules: fund plus 2 JVs); Blue Owl 2026-09-30 and 2026-06-30 (30-32 tables, 2 schedules: fund, unfunded commitments);
Apollo 2026-09-30 and 2026-06-30 (52-53 tables, 1 schedule); HPS 2026-06-30 and 2026-03-31 (26 tables, 3 schedules: fund, JV,
JV commitments). Column listing of the models read: `q_t0_0_describe.sql`.

## 1. Printed total rows and their blocks

Total-row candidate: a row of a schedule table that carries a visible us-gaap `InvestmentOwnedAtFairValue` fact and is not
the printed row of any position. Kinds: `label_total` (first non-empty cell starts with "total"), `aggregate_role`,
`no_identifier`, `other` (1 row, Ares 2026-03-31, not used).

FINDING (M): most subtotals have NO LABEL; their first cell is the cost figure. Latest filing per fund
(`q_t0_1b_kinds.sql`, `q_t0_1c_unlabelled_rows.sql`): Ares 1 labelled, 412 unlabelled (388 issuer subtotals, 24 industry
subtotals summing to the fund); BCRED 35 labelled (report said 39, see above), 162 unlabelled (industry within class within
affiliation), plus 3 cash-bucket rows; Blue Owl 16 labelled, 61 unlabelled; Apollo 57 labelled, 243 unlabelled (issuer);
HPS 112 labelled (report said 111), 6 unlabelled. The 2026-11-29 baseline section 5 searched only rows starting "Total" and
so under-reported (it said Ares prints only "Total investments").

Every total row's fair value sits on a context with no investment identifier (role not_schedule, rule 1), except BCRED's
cash-bucket rows (aggregate by rule 5) (`q_t0_4e_roles_on_total_rows.sql`). Printing unit: 1,000 for four funds; Ares 0.1M,
and 1M on some rows (`q_t0_1b_kinds.sql`, columns min_unit and max_unit).

Membership rules:
- Rule set A (fixed BEFORE any sum). R1, labelled rows: the block opens at the nearest heading above, same schedule, not a
  continuation, whose text matches the label without "Total"; none = undetermined. R1grand: every position above in the
  schedule. R3, unlabelled rows (written after looking at 5 rows per fund, before any sum): the block opens at the later of
  (a) the nearest non-continuation heading above and (b) for issuer-axis rows, the row before the nearest position row with a
  non-empty first-column cell. Members: positions after corrections whose printed row lies strictly between the opening row
  and the total row, same schedule; fair value is the corrected value, counted only when its status is normalised or
  corrected.
- R2 (stated before running): open at the previous labelled total. Ties far less often (BCRED class 15/21 against 20/21; HPS
  class 2/12 against 12/12). Not used (`q_t0_1e_status.sql`, columns r2_w5 and r2_not).
- Rule set B (FITTED, written after seeing A's misses). Labelled rows: open at the earliest matching heading, continuation or
  not, after the previous total with the same label. Unlabelled rows: the earliest heading with the same text after the
  previous total; if none, R3b for issuer rows, otherwise the previous total. A "joint venture" label is not a grand total.
- Rule C (hand-written affiliation membership): HPS contiguous blocks; BCRED positions under any heading containing
  "- <affiliation>" (`q_t0_1i_affiliation.sql`).

Latest two filings (`q_t0_1g_fund_table.sql`; reproduced). Every tie is exact: no block ties within 1 to 5 units without
tying exactly (one exception: Ares under B, 2 blocks within 5 units).

| Fund | Rule set | Blocks | Exact | Not tied | Undetermined | Empty |
|---|---|---:|---:|---:|---:|---:|
| Ares | A | 833 | 833 | 0 | 0 | 0 |
| Ares | B | 833 | 775 | 26 | 0 | 30 |
| BCRED | A | 405 | 364 | 33 | 8 | 0 |
| BCRED | B | 405 | 377 | 18 | 10 | 0 |
| Blue Owl | A | 153 | 117 | 12 | 24 | 0 |
| Blue Owl | B | 153 | 121 | 8 | 24 | 0 |
| Apollo | A | 600 | 537 | 63 | 0 | 0 |
| Apollo | B | 600 | 600 | 0 | 0 | 0 |
| HPS | A | 235 | 217 | 6 | 8 | 4 |
| HPS | B | 235 | 221 | 2 | 8 | 4 |

The best rule set per fund (A for Ares, B for the others) was chosen after seeing the sums: it is a fact about each filer's
layout, and the B tie rates are FITTED (the rules were written from these filings, so these rates are not an estimate for
other filings; see "Holdout").

Remaining misses under the best rule set (`q_t0_1f_misses.sql` for A, `q_t0_1h_b_misses.sql` for B); each equals one
identified row:
- BCRED, 18 blocks: "Other Cash", "Total Cash", "Total Portfolio Investments, Cash", in 3 schedules across 2 filings. Each
  differs by exactly the "Other Cash and Cash Equivalents" row (2,001.162M at 2026-06-30; 2,133.680M at 2026-03-31), a
  cash-bucket aggregate, not a position.
- Blue Owl, 8 blocks: the 3 affiliation totals and "Total Investments" per filing. Each differs by the printed "misc. debt
  commitments" line (16.524M at 2026-09-30; 23.33M at 2026-06-30). The 314 and 317 commitment positions are printed in
  schedule 2, which sums to exactly that amount (`q_t0_2a_positions_by_schedule.sql`).
- HPS, 2 blocks: the JV's "Total Investment Portfolio and Cash" differs by the JV's "Cash" row (61.259M; 49.783M).

Undetermined or empty:
- BCRED: Structured Finance Obligations (no heading with that text); affiliation totals (affiliation is nested inside each
  class section; under rule C 4 of 6 tie; "controlled/affiliated (ex JV)" differs by exactly the JV positions plus the cash
  positions, 1,660.325 + 14.844 at 2026-06-30) (`q_t0_1i_affiliation.sql`); the "Investments in Joint Ventures" total.
- Blue Owl: 12 class totals per filing whose words differ from the heading's.
- HPS: 3 affiliation totals with the words in a different order (rule C: 6 of 6 tie); the bare "Total" of the JV commitments
  schedule (the schedule sums to it); the JV's "Cash" and "Total Cash" (no position).
- Ares (rule A): 0 in the latest two filings; one block at 2026-03-31 (row 1523) where an issuer subtotal shares its line with
  an industry total (`q_t0_1f_misses.sql`).

Why A missed where B tied: Apollo (63) R3b treated a second legal entity under one issuer heading as the start of the issuer
(2026-09-30 row 278, missing row 276, 3.120M = the difference). BCRED (15), Blue Owl (4): the opening heading is printed only
as "(continued)" or a page-top repeat (BCRED 2026-06-30 row 1629 picked up row 1604, 100.074M = the difference). HPS (4):
`int_page_heading` flags a NEW page-top section heading as a continuation (2026-06-30 row 1220 "Financial Services")
(`q_t0_eye_hps_heading.sql`).

Eye check (printed fair values added by hand; every block matched its printed total and the SQL status). The accession and
row window are written in each file (a = blocks that tie, b = the misses):
- Ares 2026-09-30 rows 122, 127, 130, 136, 141 (`q_t0_eye_ares_a.sql`, `q_t0_eye_ares_b.sql`).
- BCRED 2026-06-30 rows 294 (30 positions across two tables), 310, 316, 320; misses 1602-1660 (`q_t0_eye_bcred_a.sql`,
  `q_t0_eye_bcred_b.sql`).
- Blue Owl 2026-09-30 rows 211, 219, 223, 227, 235, 778, 784; misses 767-800 (`q_t0_eye_blueowl_a.sql`,
  `q_t0_eye_blueowl_b.sql`).
- Apollo 2026-09-30 rows 210, 215, 220, 225, 232, 235, 242, 246, 247; misses 268-280 (`q_t0_eye_apollo_a.sql`,
  `q_t0_eye_apollo_b.sql`).
- HPS 2026-06-30 rows 264 (36 positions), 270, 276, 287, 292, 297; the "Financial Services" and "Diversified Consumer
  Services" heading rows (`q_t0_eye_hps_a.sql`, `q_t0_eye_hps_heading.sql`).
The listing of the first candidate rows used to choose these windows is `q_t0_1d_first_rows.sql`. The measuring run's generic
window query had placeholders (ACC, LO, HI) and is not copied.

Could not determine: totals whose label words differ from any heading; totals over non-contiguous rows (BCRED affiliation);
totals whose members sit in another schedule (Blue Owl commitments); one shared line (Ares 2026-03-31). Every total seen is
printed BELOW its block.

Cannot show: offsetting errors; a row under the right heading with the wrong value; whether a heading means what it says;
that the B tie rates are a fair estimate.

## 2. Blocks continuing across a page (`q_t0_2b_continuation.sql`; best rule set, grand totals excluded)

| Fund | Filing | Tables | Blocks | Spanning >1 table | Positions in them | How the continuation is printed |
|---|---|---:|---:|---:|---:|---|
| Ares | 09-30 | 67 | 412 | 51 | 1,366 | nothing: 45 pages start on a position row, 6 a total alone at page top |
| Ares | 06-30 | 67 | 419 | 54 | 1,418 | nothing: 47 and 8 |
| BCRED | 06-30 | 80 | 188 | 28 | 1,885 | "(continued)" in all 28; 10 also repeat a heading without the word |
| BCRED | 03-31 | 84 | 193 | 30 | 1,972 | "(continued)" in all 30; 9 repeat without the word |
| Blue Owl | 09-30 | 30 | 64 | 16 | 493 | mostly nothing (14 pages start on a position); 2 repeats without the word |
| Blue Owl | 06-30 | 31 | 63 | 16 | 515 | same |
| Apollo | 09-30 | 53 | 299 | 30 | 655 | a new lower-level (issuer) heading at the page top |
| Apollo | 06-30 | 53 | 299 | 27 | 657 | same |
| HPS | 06-30 | 26 | 110 | 18 | 742 | nothing: 12 pages start on a position, 5 totals alone on a page |
| HPS | 03-31 | 26 | 109 | 22 | 786 | nothing: 18 and 3 |

Spanning blocks that do not tie: only Blue Owl's affiliation totals (the commitments; 3 per filing). The position counts
include fund-wide affiliation and industry blocks: exposure to page breaks, not risk.

## 3. Blast radius of changing roles (a code search of the repository, no query file; not repeated in T0)

Reads `aggregate`, 11 places: `int_source_row.sql`; `macros/role_text_rules.sql`; `seeds/role_pattern.csv` and accepted
values `seeds/_seeds.yml:108`; accepted values `_intermediate.yml:168`; `tests/ci_fixture_expected_roles.sql` (4 rows; it also
fails on any row with no expectation); `tests/concept_release_unmatched_fixture.sql`; unit tests
`int_source_row_rule_order_and_cross_check`, `int_source_row_fund_position_rule`, `int_field_read_statuses_and_tiers`,
`int_repeated_commitment_value_structure`.

Reads `not_schedule`: models `int_role_structure`, `int_row_corrected.sql:48` (the rule-3 path and, more important, the rule-1
path behind `correction_adds_row`), `cmp_row_set.sql:217`; tests `int_row_corrected_promotion_rules`,
`ci_fixture_expected_roles` (5 rows), `ci_fixture_expected_corrections`, `concept_release_unmatched_fixture`; 8 unit tests
(`cmp_row_set_catch_all_causes`, `cmp_row_set_early_causes`, `int_role_structure_cash_axis_with_affiliation`,
`int_role_structure_filer_fair_value_passes_rule_3`, `int_correction_target_key_routes`, `int_correction_screen_outcomes`,
`int_row_corrected_row_rules`, `int_correction_application_outcomes`).

Counts rows per role: `int_source_row_unresolved: 470` (dbt_project.yml:547; 72 of them are Apollo printed totals); the 18
`cmp_*` cause ceilings (their causes test `not_schedule` rule 3 and `unresolved`); `int_field_read_ten_rows_per_position`.
NO ceiling counts aggregate or not_schedule directly.

Indirect readers (filter `role = 'position'`): `int_field_read`, `int_page_position`, `int_correction_target`,
`int_repeated_commitment_value`, `int_rate_adjacent`, `int_row_corrected`, `cmp_row_set`, `cmp_excluded_quarter`, macro
`concept_release_unmatched`. (I) Moving rows from not_schedule to aggregate leaves `is_published` false either way.

## 4. Double recognition and leaks

Double recognition (`q_t0_4c_double.sql`, `q_t0_4d_double_hidden.sql`, `q_t0_4f_double_by_quarter.sql`; all selected
filings). A context counts if it is aggregate by rules 4 to 6 and either sits on a printed "Total" row or has a twin (a
context in the same filing with no identifier, only class, industry or affiliation members, same date, same fair value).

| Fund | Aggregates by rules 4-6 | On a printed "Total" row | With a twin |
|---|---:|---:|---:|
| Ares | 404 | 0 | 11 (outside the schedule) |
| BCRED | 47 | 0 | 0 |
| Blue Owl | 62 | 0 | 31 (outside the schedule) |
| Apollo | 1,253 | 384 (2023-03-31 to 2025-03-31) | 379 |
| HPS | 0 | 0 | 0 |

(M) Reproduced from `q_t0_4c_double.sql`: Ares 6 + 398, BCRED 47, Blue Owl 62, Apollo 2 + 382 + 869; the 384 is the sum of
`q_t0_4f_double_by_quarter.sql`; the Apollo twin count is 2 + 377. HPS has no row in the output (0).

No twin is printed on the same row. In the scope filings no context is recognised twice. Examples: Apollo "Aerospace &
Defense" 303,037,000; Apollo "Automobile Components" 184,604,000; Apollo "Total Pharmaceuticals" (rule 4) 376,477,000; Ares
"Senior Direct Lending Program, LLC" 1,117,000,000 (twin c-4569); Blue Owl "Fifth Season Investments LLC" 345,840,000 (twin
c-624; `q_t0_4c_double.sql` lists other Blue Owl examples than `q_t0_4d_double_hidden.sql`; the examples are samples, the counts
are the same).

Leaks (`q_t0_4a_leaks.sql`, `q_t0_4b_leak_rows.sql`): printed total rows with role position: 0, every fund and quarter. Role
unresolved: Apollo only, 72 rows over 9 quarters (2023-03-31 to 2025-03-31), industry and grand total rows tagged on
identifier contexts labelled with the industry name and no "Total"; none published. Latest two filings: 0. Per quarter
(rows): 2023-03-31 4; 06-30 4; 09-30 6; 12-31 4; 2024-03-31 14; 06-30 15; 09-30 10; 12-31 7; 2025-03-31 8.

Cannot show: an UNLABELLED subtotal tagged on a position context looks like a position row; this measure would not find it.

## 5. Industry totals (`q_t0_5a_industry.sql`; latest two filings)

| Fund | Industry blocks | Rule A | Rule B |
|---|---|---|---|
| Ares (unlabelled) | 24 / 25 | all tie | wrong rule for Ares |
| BCRED (unlabelled) | 162 / 167 | 156 / 162 tie | all tie |
| Blue Owl (unlabelled) | 61 / 60 | 59 / 58 tie | all tie |
| Apollo (labelled) | 54 / 54 | all tie | all tie |
| HPS (labelled, plus 5 JV rows) | 97 / 96 | 96 / 95 tie | all tie |

(Counts are per filing, latest then earlier. BCRED and HPS include one labelled and five unlabelled rows respectively, as the
query's `kind` column shows.) Every rule-A miss is a heading-recognition case. Cannot show: a position printed under the
wrong industry heading still sits inside the block and ties.

## 6. Known defects at 2026-03-31 (`q_t0_6a_sum_check.sql`, the sum check's own basis)

HPS: filed 25,007.853M, published 25,007.853M, difference 0. BCRED: filed 80,469.381M, published 81,123.110M including
653.729M of cash; on the ex-cash basis its wrapper declares, difference 0. The other three funds also tie at 2026-03-31
and 2026-06-30 (Apollo on the ex-cash basis, see "Reproduction in T0"). The blocks at 2026-03-31 tie too, apart from the
explained structural cases.

Conclusion: both recorded defects (HPS about 6 pct over; BCRED 11 dropped positions) are PRODUCTION-side; this warehouse does
not reproduce them and the block check cannot show them here. To test them in production (I, not tried): production rows
keyed by filing and context (the bridge `cmp_row_set` uses), placed on printed rows through `int_page_position`, then the same
block sums on production's fair values. Cannot show that production is wrong in the way recorded.

## What this means for the design

| Fund | Page reconciliation? | Main obstacle | Layout facts a rule must carry |
|---|---|---|---|
| Ares | Yes: 833/833 (M); no class totals in the schedule | subtotals unlabelled; issuer groups have no heading | totals below the block; issuer starts on a position row; nothing printed at page breaks |
| BCRED | Partly: 377/405 (M) | affiliation nested inside class; cash-bucket aggregate row is a block member; JV total | "(continued)" headings; three nesting levels; unlabelled industry rows |
| Blue Owl | Partly: industry all tie under B (M); class totals undetermined | label words differ from headings; commitments live in another schedule | members in another schedule; repeats without "continued" |
| Apollo | Yes: 600/600 under B (M) | issuer headings group several entities; filings to 2025-03-31 tag totals on identifier contexts | issuer heading rows |
| HPS | Yes apart from affiliation word order and JV schedules (221/235, plus 6/6 affiliation) (M) | page model mislabels page-top headings as continuations | page-top repeats; totals alone at page top |

- Tolerance: every tie was exact in printing units (M). Use 0, or 1 unit as margin; wider would mostly hide membership errors
  (I).
- Membership needs per-filer layout data; one rule was measured not to fit all five (M). Per filer (I): whether issuer groups
  have their own heading; whether totals carry a label; how affiliation nests; where commitments are listed.
- Heading model: the block check depends on the continuation flag of `int_page_heading`, wrong at HPS page tops (M). Treating a
  total row as the end of a section would remove most of rule A's misses (I).
- Roles: making printed totals aggregate collides with no existing aggregate in current filings; it does in Apollo's 2023 to
  2025 filings, 384 contexts (M). The guards that would notice a role change: CI fixture role expectations, 12 unit tests, the
  rule-1 path of `correction_adds_row`, `int_source_row_unresolved` (M).
- Not a correctness test: with unlabelled subtotals at every issuer and industry the check is likely strong on missing,
  duplicated or wrongly valued rows (I). It cannot catch a right value with a wrong meaning.

## T0: what was built, and what this cannot show

Built: the queries in `warehouse/scripts/totals/` (prefix `q_t0_`, 30 measurement queries plus `q_t0_holdout.sql`), this
baseline, the holdout record `holdout_2026-11-30.csv`, a README paragraph. No model, seed, test or wrapper changed.

This cannot show: that any total or any block is right (a tie is consistency); that the layout rules will hold on filings not
yet read (the holdout is for that); anything about production's data.

## Holdout

Rule (T0, binding for the slice): task T5 writes layout rules from the FITTED filings only. Nothing reads blocks, totals or
page layout of a HOLDOUT filing before T5's single acceptance run. Counting positions per filing (the query below) is
allowed; it reads no block.

- Fitted: for each fund, the two filings the measurements used, which are the two latest loaded (listed per fund below).
- Holdout: every other filing of that fund in the warehouse.
- Source: `q_t0_holdout.sql` (filings in `int_row_corrected`, published positions = rows with `is_published`). The record is
  also `holdout_2026-11-30.csv` (cik, accession, report_date, role); it is read by T5's acceptance query, not by any model.
- Known contamination (M, see "Reproduction in T0"): the measuring run's tables and queries also read the 2026-03-31 filing of
  Ares, Blue Owl and Apollo (counts of total rows, roles and the Ares row-1523 block), and the double-recognition and leak
  measures (section 4) read the role of total-row contexts in every filing of every fund. Controller ruling (T0 review,
  2026-11-30): those three 2026-03-31 filings carry role `seen` in `holdout_2026-11-30.csv`, not `holdout`. T5 may not write
  rules from them; its acceptance run reports `fitted`, `seen` and `holdout` apart, and only `holdout` counts as unseen
  evidence. The section-4 role reads (every filing) read roles, not block membership, and do not disqualify a filing.
  The role measures in section 4 read no block sums.

Counts per fund (`q_t0_holdout.sql`):

| Fund | Fitted filings | Fitted positions | Holdout filings | Holdout positions |
|---|---:|---:|---:|---:|
| Ares (0001287750) | 2 | 2,861 | 15 | 18,340 |
| BCRED (0001803498) | 2 | 2,525 | 14 | 13,006 |
| Blue Owl (0001812554) | 2 | 1,639 | 13 | 8,888 |
| Apollo (0001837532) | 2 | 1,592 | 13 | 6,492 |
| HPS (0001838126) | 2 | 1,609 | 12 | 6,833 |

Positions are published positions per filing summed over the filings. (BCRED and HPS: the fund-level published count; JV
schedule positions are not published and are not counted. `rows_all` in the query output counts them.)

Fitted filings: Ares 2026-09-30, 2026-06-30; BCRED 2026-06-30, 2026-03-31; Blue Owl 2026-09-30, 2026-06-30; Apollo 2026-09-30,
2026-06-30; HPS 2026-06-30, 2026-03-31.

Every filing (fitted and holdout), by fund, newest first:

| cik | accession | report_date | role | published positions |
|---|---|---|---|---:|
| 0001287750 | 0001628280-26-067383 | 2026-09-30 | fitted | 1422 |
| 0001287750 | 0001628280-26-050307 | 2026-06-30 | fitted | 1439 |
| 0001287750 | 0001628280-26-027688 | 2026-03-31 | holdout | 1419 |
| 0001287750 | 0001287750-26-000006 | 2025-12-31 | holdout | 1409 |
| 0001287750 | 0001287750-25-000046 | 2025-09-30 | holdout | 1383 |
| 0001287750 | 0001287750-25-000038 | 2025-06-30 | holdout | 1355 |
| 0001287750 | 0001287750-25-000020 | 2025-03-31 | holdout | 1323 |
| 0001287750 | 0001287750-25-000007 | 2024-12-31 | holdout | 1302 |
| 0001287750 | 0001287750-24-000054 | 2024-09-30 | holdout | 1250 |
| 0001287750 | 0001287750-24-000039 | 2024-06-30 | holdout | 1236 |
| 0001287750 | 0001287750-24-000028 | 2024-03-31 | holdout | 1184 |
| 0001287750 | 0001287750-24-000011 | 2023-12-31 | holdout | 1157 |
| 0001287750 | 0001287750-23-000045 | 2023-09-30 | holdout | 1117 |
| 0001287750 | 0001287750-23-000036 | 2023-06-30 | holdout | 1161 |
| 0001287750 | 0001287750-23-000021 | 2023-03-31 | holdout | 1032 |
| 0001287750 | 0001287750-23-000010 | 2022-12-31 | holdout | 1021 |
| 0001287750 | 0001287750-22-000052 | 2022-09-30 | holdout | 991 |
| 0001803498 | 0001803498-26-000048 | 2026-06-30 | fitted | 1234 |
| 0001803498 | 0001803498-26-000031 | 2026-03-31 | fitted | 1291 |
| 0001803498 | 0001803498-26-000014 | 2025-12-31 | holdout | 1285 |
| 0001803498 | 0001803498-25-000081 | 2025-09-30 | holdout | 1216 |
| 0001803498 | 0001803498-25-000062 | 2025-06-30 | holdout | 1185 |
| 0001803498 | 0001803498-25-000038 | 2025-03-31 | holdout | 1097 |
| 0001803498 | 0001803498-25-000021 | 2024-12-31 | holdout | 1085 |
| 0001803498 | 0001803498-24-000062 | 2024-09-30 | holdout | 990 |
| 0001803498 | 0001803498-24-000044 | 2024-06-30 | holdout | 869 |
| 0001803498 | 0001803498-24-000022 | 2024-03-31 | holdout | 776 |
| 0001803498 | 0001803498-24-000007 | 2023-12-31 | holdout | 782 |
| 0001803498 | 0001803498-23-000021 | 2023-09-30 | holdout | 770 |
| 0001803498 | 0001803498-23-000017 | 2023-06-30 | holdout | 755 |
| 0001803498 | 0001803498-23-000012 | 2023-03-31 | holdout | 772 |
| 0001803498 | 0001803498-23-000008 | 2022-12-31 | holdout | 701 |
| 0001803498 | 0001803498-22-000021 | 2022-09-30 | holdout | 723 |
| 0001812554 | 0001812554-26-000060 | 2026-09-30 | fitted | 807 |
| 0001812554 | 0001812554-26-000047 | 2026-06-30 | fitted | 832 |
| 0001812554 | 0001812554-26-000027 | 2026-03-31 | holdout | 864 |
| 0001812554 | 0001812554-26-000011 | 2025-12-31 | holdout | 882 |
| 0001812554 | 0001812554-25-000081 | 2025-09-30 | holdout | 780 |
| 0001812554 | 0001812554-25-000052 | 2025-06-30 | holdout | 775 |
| 0001812554 | 0001812554-25-000030 | 2025-03-31 | holdout | 754 |
| 0001812554 | 0001812554-25-000009 | 2024-12-31 | holdout | 714 |
| 0001812554 | 0001812554-24-000062 | 2024-09-30 | holdout | 717 |
| 0001812554 | 0001812554-24-000043 | 2024-06-30 | holdout | 718 |
| 0001812554 | 0001812554-24-000027 | 2024-03-31 | holdout | 634 |
| 0001812554 | 0001812554-24-000014 | 2023-12-31 | holdout | 569 |
| 0001812554 | 0001812554-23-000030 | 2023-09-30 | holdout | 536 |
| 0001812554 | 0001812554-23-000022 | 2023-06-30 | holdout | 493 |
| 0001812554 | 0001812554-23-000014 | 2023-03-31 | holdout | 452 |
| 0001837532 | 0001193125-26-449955 | 2026-09-30 | fitted | 786 |
| 0001837532 | 0001193125-26-341358 | 2026-06-30 | fitted | 806 |
| 0001837532 | 0001193125-26-215667 | 2026-03-31 | holdout | 778 |
| 0001837532 | 0001193125-26-102386 | 2025-12-31 | holdout | 757 |
| 0001837532 | 0001193125-25-277723 | 2025-09-30 | holdout | 743 |
| 0001837532 | 0000950170-25-105984 | 2025-06-30 | holdout | 683 |
| 0001837532 | 0000950170-25-068013 | 2025-03-31 | holdout | 658 |
| 0001837532 | 0000950170-25-038785 | 2024-12-31 | holdout | 587 |
| 0001837532 | 0000950170-24-124223 | 2024-09-30 | holdout | 535 |
| 0001837532 | 0000950170-24-094137 | 2024-06-30 | holdout | 473 |
| 0001837532 | 0000950170-24-058684 | 2024-03-31 | holdout | 347 |
| 0001837532 | 0000950170-24-031479 | 2023-12-31 | holdout | 284 |
| 0001837532 | 0000950170-23-061985 | 2023-09-30 | holdout | 238 |
| 0001837532 | 0000950170-23-041830 | 2023-06-30 | holdout | 217 |
| 0001837532 | 0000950170-23-021206 | 2023-03-31 | holdout | 192 |
| 0001838126 | 0001628280-26-056772 | 2026-06-30 | fitted | 796 |
| 0001838126 | 0001628280-26-033248 | 2026-03-31 | fitted | 813 |
| 0001838126 | 0001628280-26-020206 | 2025-12-31 | holdout | 825 |
| 0001838126 | 0001838126-25-000073 | 2025-09-30 | holdout | 804 |
| 0001838126 | 0001838126-25-000055 | 2025-06-30 | holdout | 769 |
| 0001838126 | 0001838126-25-000031 | 2025-03-31 | holdout | 713 |
| 0001838126 | 0001838126-25-000017 | 2024-12-31 | holdout | 639 |
| 0001838126 | 0001838126-24-000079 | 2024-09-30 | holdout | 548 |
| 0001838126 | 0001838126-24-000061 | 2024-06-30 | holdout | 496 |
| 0001838126 | 0001838126-24-000038 | 2024-03-31 | holdout | 455 |
| 0001838126 | 0001838126-24-000022 | 2023-12-31 | holdout | 442 |
| 0001838126 | 0001838126-23-000080 | 2023-09-30 | holdout | 401 |
| 0001838126 | 0001838126-23-000056 | 2023-06-30 | holdout | 377 |
| 0001838126 | 0001838126-23-000040 | 2023-03-31 | holdout | 364 |

