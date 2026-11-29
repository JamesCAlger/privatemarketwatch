# Baseline: text slice L, the label (2026-11-27)

Branch `warehouse-text-spec`. One section per task. Queries are named SQL files under `warehouse/scripts/text/`
(prefix `q_l<task>_`), run against `warehouse/target/warehouse.duckdb` after the build of that task.

**Agreement is not correctness.** Label and page are typed by the same filer; where they agree both can be wrong.
Agreement with the page, production or a correction says nothing more. **No page was read by a person**: "the page"
means the printed rows and cells of the filed layer (`int_page_*`), matched by code.

## 1. Task L1: the label row (`int_label`)

### What was built

- **`int_label`** (`models/intermediate/int_label.sql`): one row per (accession, context_id) for every context of the
  parsed filings of the five funds that has an investment identifier label (`int_context_feature.identifier_label`).
  `label_filed` is the label as filed; `label` is the same except on an applied relabel. The affiliation segment, the
  trailing row number and the fund's marker phrase are located by character position in `label` (start, end) and not
  removed. Each located part carries its rule id and grade. Two extra holds beside the row number:
  `row_number_shape_excluded` (a tranche or series name ending in a digit) and `row_number_held` (the page prints the
  same number at the end of a text cell of the label's own printed row).
- **Relabels.** The 202 corrections of kind `relabel` (store `wrapper:relabelled_contexts`, field `identifier`) now
  act at a new step `label`: seed `correction_field` row `identifier` (step `label`, layer field `label`);
  `int_correction_screen` and `int_correction_application` handle that step (the value is text, not a number; two
  relabels of one context with different text conflict). `int_label` reads the applied ones. No other label changes.
- **Patterns are data.** Seed `label_part_pattern` (one row per part, one capture group): `affiliation`, `row_number`,
  `row_number_exclude`. They are the same for all five funds, so they are a seed, not five wrapper rules: every
  affiliation spelling measured (`q_l1_aff_segments.sql`) and the row-number shapes (`q_l1_row_number_shapes.sql`,
  `q_l1_row_number_odd.sql`) occur across funds, and the one fund-specific thing, the marker phrase, is a fund rule.
  The marker is a rule in the Apollo wrapper copy `warehouse/wrappers/0001837532.json` (`reading_rules`, target and
  action `label_marker`, parameter `{"phrase": "Investment Type", "source_grade": "untested"}`, evidence, no dates:
  the phrase is in the labels of all 15 quarters). New action `label_marker` in seed `reading_action`. Loader
  unchanged (version 8); `load_readings.ps1` run; production wrappers untouched.
- **Macro `label_parts`** (`macros/label_parts.sql`) holds the locating logic so a test can run the real seed
  patterns on invented labels.
- Grades: every located part is `untested`. No check accepts a pattern; the later name models compare page and label.

### Counts (and the query file for each)

Every context with a label, per fund. Query files: `q_l1_counts_fund.sql`,
`q_l1_counts_fund_held.sql`, `q_l1_counts_published.sql`, `q_l1_counts_quarter.sql`.

| Fund | Contexts with a label | Relabelled | Affiliation segment | Row number taken | Marker |
|---|---:|---:|---:|---:|---:|
| Blue Owl (0001812554) | 23,985 | 202 | 4,889 | 2,389 | 0 |
| BCRED (0001803498) | 58,501 | 0 | 7,443 | 14,771 | 0 |
| Apollo (0001837532) | 19,323 | 0 | 0 | 13 | 14,705 |
| Ares (0001287750) | 55,038 | 0 | 332 | 14,170 | 0 |
| HPS (0001838126) | 20,335 | 0 | 4,718 | 11,777 | 0 |

(Contexts include comparative-period and aggregate contexts; the baseline's position counts are the published ones,
below.) Row numbers taken are fewer than the numbers that end a label: see the held and excluded counts.

Published positions only (`q_l1_counts_published.sql`), beside the L0 baseline figures (positions 21,191 / 15,531 /
10,527 / 8,034 / 8,442):

| Fund | Positions with a label | Affiliation | Row number | Marker | Relabelled |
|---|---:|---:|---:|---:|---:|
| Ares | 21,191 | 91 | 7,282 | 0 | 0 |
| BCRED | 15,531 | 3,792 | 6,698 | 0 | 0 |
| Blue Owl | 10,527 | 2,694 | 1,048 | 0 | 202 |
| Apollo | 8,024 | 0 | 0 | 7,738 | 0 |
| HPS | 8,442 | 2,429 | 6,030 | 0 | 0 |

Against L0: Ares 91 affiliation and HPS 2,429 equal the L0 counts; BCRED 3,792 against 3,793 (one label, "Aerospace
& Defense | ... No | n-Affiliated Issuer", has a pipe inside "Non-"; not located); Apollo 8,024 labelled positions
(8,034 less the 10 cash rows with no label) and the marker on 7,738 against 7,737 (L0's test was case sensitive; one
label spells it "investment Type", `q_l1_held_and_marker_case.sql`). No row number is taken on any published Apollo
position.

Per fund and quarter: `q_l1_counts_quarter.sql` (every context with a label; affiliation, row number and marker
counts per fund and filing period end). Format changes show as in L0: affiliation segments begin at 2025-12-31 for
Blue Owl, BCRED and HPS and at 2026-09-30 for Ares (the 332 Ares contexts of that quarter). Marker counts are
non-zero in all 15 Apollo quarters.

| Quarter | Blue Owl aff / num | BCRED aff / num | Apollo marker / num | Ares aff / num | HPS aff / num |
|---|---|---|---|---|---|
| 2022-09-30 | n/a | 0 / 328 | n/a | 0 / 419 | n/a |
| 2022-12-31 | n/a | 0 / 778 | n/a | 0 / 449 | n/a |
| 2023-03-31 | 0 / 106 | 0 / 678 | 367 / 2 | 0 / 539 | 0 / 480 |
| 2023-06-30 | 0 / 114 | 0 / 671 | 401 / 2 | 0 / 860 | 0 / 496 |
| 2023-09-30 | 0 / 139 | 0 / 711 | 430 / 2 | 0 / 766 | 0 / 508 |
| 2023-12-31 | 0 / 199 | 0 / 622 | 470 / 0 | 0 / 768 | 0 / 534 |
| 2024-03-31 | 0 / 216 | 0 / 775 | 643 / 0 | 0 / 883 | 0 / 617 |
| 2024-06-30 | 0 / 247 | 0 / 855 | 758 / 0 | 0 / 913 | 0 / 648 |
| 2024-09-30 | 0 / 200 | 0 / 1,010 | 797 / 1 | 0 / 895 | 0 / 712 |
| 2024-12-31 | 0 / 129 | 0 / 932 | 873 / 2 | 0 / 931 | 0 / 795 |
| 2025-03-31 | 0 / 158 | 0 / 1,165 | 1,228 / 4 | 0 / 1,004 | 0 / 1,032 |
| 2025-06-30 | 0 / 159 | 0 / 1,127 | 1,286 / 0 | 0 / 1,018 | 0 / 1,098 |
| 2025-09-30 | 0 / 170 | 0 / 1,156 | 1,363 / 0 | 0 / 1,019 | 0 / 1,127 |
| 2025-12-31 | 1,034 / 152 | 2,361 / 1,228 | 1,379 / 0 | 0 / 886 | 1,463 / 1,151 |
| 2026-03-31 | 1,057 / 140 | 2,570 / 1,360 | 1,556 / 0 | 0 / 902 | 1,636 / 1,293 |
| 2026-06-30 | 1,411 / 133 | 2,512 / 1,375 | 1,568 / 0 | 0 / 843 | 1,619 / 1,286 |
| 2026-09-30 | 1,387 / 127 | not filed | 1,586 / 0 | 332 / 1,075 | not filed |

("aff / num" = contexts with an affiliation segment / contexts with a row number taken. Apollo's row numbers, 13
contexts in 2023-2025, are discussed below.)

### The relabels: outcome and the slice 5 ceilings

`q_l1_relabel_targets.sql`: 202 relabel corrections, 202 target rows, 202 contexts, 1 filing (0001812554-26-000027),
all Blue Owl, none with an empty value. Before this task their outcome in `int_correction_application` was
`deferred | field_not_held` (202). Now it is `applied` (step `label`, value before the filed label, value after the
corrected label) on all 202. The list is the applied rows of `int_correction_application` where `step = 'label'`
(and `int_label.relabel_correction_id`); `tests/int_label_relabels.sql` fails if the count is not 202, the filings
not 1, or an `int_label` label is not the correction's text.

Slice 5 ceilings that moved, both named in `dbt_project.yml` (`correction_outcome_max`): `applied|` 1,509 to 1,711
(+202) and `deferred|field_not_held` 2,541 to 2,339 (-202). No other ceiling moved. The slice 5 test
`int_correction_applied_changes_field` (an applied correction names a field row of `int_field_corrected`) now skips
step `label`, because a label is text with no field row; the label rows are tested in `int_label_relabels`.

### Row numbers not taken, and why (`q_l1_number_not_taken.sql`, `q_l1_held_and_marker_case.sql`)

A trailing number that is part of a name is the main risk. Published positions whose label ends in 1 or 2 digits but
carries no row number in `int_label`:

| Fund | Why | Positions | Distinct labels |
|---|---|---:|---:|
| BCRED | tranche or series name ("Class E1", "Class ER2", "Class E1R3") | 90 | 39 |
| BCRED | digit after a hyphen ("CLO 2019-1", "Ltd 2020-1") | 20 | 2 |
| BCRED | **the page prints the number** ("Pikes Peak CLO 3") | 7 | 4 |
| HPS | tranche or series name | 8 | 6 |
| HPS | digit after a hyphen | 2 | 1 |
| Apollo | digit after a slash ("Maturity Date 12/7/29") | 2 | 1 |
| Apollo | the last 1-2 digits follow a digit (the 4-digit year that ends the rate and maturity text) | 7,769 | 4,440 |
| Ares | the last 1-2 digits follow a digit (a count at the end of a label) | 3 | 2 |

The real false-positive case: BCRED "Pikes Peak CLO 3", "Pikes Peak CLO 5", "Pikes Peak CLO 8" (and one "Rad CLO 3
..." label). The number is not a row number: the page prints "Pikes Peak CLO 3" in the issuer cell. By shape alone it is
indistinguishable from "Kaseya, Inc. 2", so `int_label` asks the page: where the label's own printed row (a published
position) has a text cell ending in the same number, the number is not taken and is held in `row_number_held`, for
every context of that filing with that label (7 contexts, 4 labels, all BCRED, all in 2024 and 2026-06-30). Baseline
test `baseline_int_label_row_number_page_held`, ceiling 7. This is the only place `int_label` reads the page, and
only to refuse a row number. The issuer and instrument are not read from it here (L4).

Shape exclusions over all contexts: BCRED 124, HPS 12 (`q_l1_counts_fund_held.sql`).

**A known limit, not tuned away.** Apollo takes a row number on 13 contexts (2023-03-31 to 2025-03-31), none of them a
published position (`q_l1_apollo_row_numbers.sql`): issuer rollup labels such as "... Version 1" and "... IOTA
Holdings 3", where the number is part of the company name and the page prints no row for them to compare. Apollo's
labels carry no row numbers. A rule saying so for that fund would clear the 13; none was added, because it would be a
second new rule kind for a count with no published effect. The shape rule cannot tell, and where the page prints
nothing the hold cannot apply.

Row-number patterns accept a number after a space, a period, a comma, a bracket or a letter. The letter case
("...loan2", "LLC2") covers dozens of distinct labels in Ares and BCRED (`q_l1_row_number_odd.sql`). A name that ends in a letter and 1-2 digits and
that the page does not print (the page prints only the same row's cells) would be taken as a row number. L3 and L5
(page against label) will show those as disagreements.

### Tests added

| Test | What it checks | Ceiling and why |
|---|---|---|
| `int_label_unchanged_without_relabel` | `label = label_filed` on every row without a relabel, and a relabel row differs | 0: a silent rewrite of a label |
| `int_label_relabels` | the applied relabels are the `int_label` relabels, label is the correction text, 202 of them on 1 filing (vars `label_relabels_applied`, `label_relabels_filings`) | 0 problems, counts exact: a different number is a different set of corrections |
| `int_label_key_unique` | one row per (accession, context_id) | 0 |
| `int_label_has_every_labelled_context` | a row for every labelled context, none else, `label_filed` = filed label | 0 |
| `int_label_part_positions` | `substr(label, start, end - start + 1)` equals the located text (affiliation, row number, marker), positions inside the label, columns all present or all absent, no overlap, held and taken never both | 0: positions that cannot cut the text out are useless |
| `int_label_marker_one_rule` | at most one marker rule per fund and filing date | 0 |
| `int_label_pattern_cases` | the real seed patterns on 33 invented labels: 18 positives and 15 false positives (Octagon Investment Partners 41, Ltd.; no row number; Class ER2, Class E1R3, Series B2, Tranche A3; CLO 2019-1; a 4-digit year; a date day; Affiliated Managers Group; Controlled Environment Systems; an affiliation phrase without a pipe) | 0 |
| unit `int_label_page_prints_number` | "Pikes Peak CLO 3" held (page prints it, footnote mark dropped, other context of the filing too); "Kaseya, Inc. 2" taken at 14; guards: a number cell and another row's text cell do not hold "Acme Co 5" | exact rows |
| unit `int_label_relabel_and_marker` | relabel applied; rejected relabel and another step's correction change nothing; marker dated by `valid_from`, other fund's filing has none; affiliation and row number together; a non-JSON rule parameter does not break the model | exact rows |
| unit tests of `int_correction_screen` and `int_correction_application` (extended) | relabel at step label passes the screen, two different relabels of one context conflict; applied with before and after; equal is no_op; a non-position target is rejected | exact rows |
| `baseline_int_label_row_number_page_held` | numbers held because the page prints them | 7 (measured): a rise means another name ends in a printed number |

### What this cannot show

- That a located part is right. The three patterns and the marker phrase are accepted by no check (grade `untested`);
  the tests show the patterns do what they say on invented labels and on the data's measured shapes.
- That a number the page does not print is a row number. A name ending in a number that the page does not print on
  the label's own row (an unpublished context, or a name split over cells) is taken as a row number.
- Whether a relabel is right. The 202 are applied because the wrapper lists them and each one's expected label is the
  filed label; L6/L8 compare them with the page (L0: the corrected label starts with the printed issuer on 199 of 202).
- That the label names the right position. Agreement of label and page is consistency: the same filer typed both, and
  no page was read by a person.
- Anything about the issuer or the instrument: the label is not split here (L3).

### Build and checks

Full build (`.\warehouse\dbt.ps1 build --threads 2`, 2026-11-27): `PASS=1187 WARN=131 ERROR=0 TOTAL=1318` (before the task:
1,159 / 130 / 0 / 1,289; the one new warning is `baseline_int_label_row_number_page_held`, 7). Python tests: 185 passed.
CI fixture build passed (`warehouse/ci/run_fixture_build.py`; the fixture's one relabel, c-19, is on a context that is
not a position, so it is now `rejected | target_not_position` instead of `deferred | field_not_held`:
`tests/ci_fixture_expected_corrections.sql` updated). The exact relabel counts in `int_label_relabels` are skipped in
the fixture, which has one invented relabel.

### Fix round 1 (controller ruling 10): no path to production

`int_label` now reads the 202 relabels straight from `stg_correction` (kind `relabel`, keyed by accession and context;
applies where its expected label equals the filed label, its text is not empty and differs, and one text per
context), not from `int_correction_application`. `int_correction_application` keeps recording the outcome on its own
side. Lineage (`dbt ls --select +int_label --resource-type model`): int_context_feature, int_field_read,
int_filing_candidate/selected, int_page_* (cell, cell_column, column, position, schedule, table), int_role_*,
int_source_row, stg_correction, stg_reading_rule, stg_filed_*, stg_v05_scope. No `stg_holdings`, no `cmp_*`, no
`int_correction_*`. The page cells that refuse a trailing number come from `int_page_position` and
`int_page_cell_column` only. Held numbers: 7 contexts (BCRED "Pikes Peak CLO 3" 2024-06-30, 2024-09-30, 2024-12-31;
"Pikes Peak CLO 5" 2024-09-30, 2024-12-31; "Pikes Peak CLO 8" 2024-12-31; one "Rad CLO 3 ..." 2026-06-30).
`pytests/test_text_models_no_production.py` selected by the prefix `int_text_`; `int_label` is added to what it checks
(`EXTRA_COVERED`). Counts unchanged: 202 applied, `applied|` 1,711, `deferred|field_not_held` 2,339. Full build
`PASS=1187 WARN=131 ERROR=0 TOTAL=1318`; 185 pytests; CI fixture passed (PASS=780, step 7 as before).

## 2. Task L2: the label split patterns as rules (`label_split`)

### What was built

- **Loader version 9** (`readings_loader/__init__.py`; the plan said 9 and the current value was 8). A new rule kind
  `label_split` (target and action) in a wrapper copy's `reading_rules`, loaded into `stg_reading_rule`. Its parameter is
  an object: `pattern` (matched in full, named groups are the parts), `parts` (the groups, in order), `separators`,
  `format`, `source_grade`; `valid_from` is required, `valid_to` may be open. The loader refuses: no `valid_from`, an
  end before the start, two rules of one fund and format that overlap in time, a pattern with look-around, a
  back-reference, a group that is not a part, parts that are not the groups in order, no must-match or no must-not-match
  example, an example that contradicts the pattern (checked with Python `re`), a separator no must-match example holds.
  Seed `reading_action` lists `label_split`.
- **The rules** are written by `scripts/text/label_split_rules_to_wrappers.py` (named script, `--check` writes nothing).
  It replaces the `label_split` entries and keeps every other entry. `accepted_rules_to_wrappers.py --check` reports no
  change after the edit, and a pytest shows a rate regeneration keeps a `label_split` entry. The rate rules were not
  edited by hand. Production wrappers under `data/overrides/` are untouched.
- **The global default** is seed `label_split_default` (one row: the whole label is the issuer, priority 10).
  `field_rule_default` is a seed of the same shape and no non-fund rule lives in `stg_reading_rule`, so this is a seed too.
- **Coverage is by date.** A fund rule covers a label when the label's period end is inside the rule's dates. The
  default applies only where no fund rule covers the date (controller ruling 1). A label a fund rule covers by date but
  does not fit is not given the default reading: it is `unparsed` in L3 and listed here.
- **Row number and affiliation.** A rule consumes the trailing row number with an unnamed group: `int_label` (L1)
  locates it and holds the numbers that belong to a name, so the pattern does not name it. The affiliation phrase after
  the instrument is the part `affiliation_marker`. Apollo's `head` is industry, brand and issuer together: L3 cuts it at
  the printed heading texts (owner 2026-11-27); the 733 brand pairs and the industry list are not loaded.

### The rules and their dates

Dates come from the first and last quarter each format appears in (`q_l2_shapes.sql`, `q_l2_draft_fit.sql`), checked
against the loaded rules by `q_l2_rule_fit.sql`. "Covers" and "fits" are published labels summed over all quarters;
one label counts once per rule that covers its date. Numbers in this section were refreshed in fix round 2 on the core text (scripts/text/q_l2f2_rule_totals.sql); the first build matched whole labels.

| Fund | Format | From | To | Covers | Fits |
|---|---|---|---|---:|---:|
| Ares | comma | 2022-09-30 | open | 21,191 | 18,344 |
| Ares | pipe | 2026-03-31 | open | 4,280 | 2,812 |
| Blue Owl | comma | 2023-03-31 | 2026-03-31 | 8,888 | 7,145 |
| Blue Owl | pipe | 2025-12-31 | open | 3,385 | 3,377 |
| BCRED | whole or dash | 2022-09-30 | open | 15,531 | 15,530 |
| Apollo | marker or lien phrase | 2023-03-31 | open | 8,024 | 8,014 |
| HPS | whole or dash | 2023-03-31 | open | 8,442 | 8,437 |

Covers per quarter (published labels): Ares 989 (2022-09-30) to 1,439 (2026-06-30); Blue Owl 452 (2023-03-31) to 882
(2025-12-31); BCRED 701 to 1,291; Apollo 191 to 799; HPS 364 to 825. Per quarter and rule, covered and fit: the output of
`q_l2_rule_fit.sql`.

Outcome per published label (`q_l2_rule_outcome.sql`; Ares, BCRED, Blue Owl, Apollo, HPS):

| | Ares | BCRED | Blue Owl | Apollo | HPS |
|---|---:|---:|---:|---:|---:|
| Published labels | 21,191 | 15,531 | 10,527 | 8,024 | 8,442 |
| Covered by no fund rule (default applies) | 0 | 0 | 0 | 0 | 0 |
| Fit two fund rules | 0 | 0 | 0 | 0 | 0 |
| Fit exactly one | 21,156 | 15,530 | 10,522 | 8,014 | 8,437 |
| Covered by date, fit by none | 35 | 1 | 5 | 10 | 5 |

(Apollo's 10 cash rows have no label, so 8,024 and not the 8,034 positions of L0.) The default applies to none of the
five funds' labels today. The 56 labels covered but not fit (51 when the patterns were first matched to the whole label, 56 on core text: the five Blue Owl labels with the affiliation before the instrument) are listed one per line by `q_l2_no_fit.sql`; baseline test
`baseline_label_split_no_fit`, ceiling 56.

### Dates against the brief

- **Ares comma: no end date.** The brief says to 2026-03-31. The format still occurs in 2026-06-30 (7 labels) and
  2026-09-30 (35 labels), so the rule stays open.
- **Ares pipe: from 2026-03-31, not 2026-06-30.** One label of 2026-03-31 is already in pipe form (then 1,431 of 1,439
  in 2026-06-30 and 1,387 of 1,422 in 2026-09-30).
- **Blue Owl comma: to 2026-03-31.** No label of 2025-12-31 is in comma form; 3 labels of 2026-03-31 are
  (`EOS Finco S.A.R.L (dba Netceed), First lien ...`), none later. Pipe form from 2025-12-31 as the brief says.
- **BCRED and HPS: one rule each** (whole name or cut at ' - ', optional trailing row number, optional affiliation
  segment), from their first quarter. The affiliation segment (from 2025-12-31) is not a separate format.
- **Apollo: one rule** with an optional marker (the wrapper's two branches). The marker is `Investment Type`, `Security
  Type` or the last word `Type` (one filed label splits the phrase: `Investment PPL Acquisition LLC Type First Lien ...`).

### Formats the brief's list does not cover (the 56 on core text; 51 at the first build)

Ares (35): no comma before the instrument (`Doxim Inc. First lien senior secured loan`, 2025-09-30 and 2025-12-31); labels
that carry a data dump (`..., First lien senior secured loan, 0.0932, SOFR (M), 0.05, 45590, ...`); an issuer-only label
with a comma (`Opal Fuels Intermediate HoldCo LLC, and Opal Fuels Inc.`); an instrument with no issuer (`Limited
partnership interests`); an instrument word the list lacks (`... revolving`). Apollo (10): money market fund and bank
account labels with no `Investment Type` and no lien phrase. HPS (5): a double pipe (`... - Preferred Stock | | Non-Affiliated
Issuer`). BCRED (1): a tab inside the label. Blue Owl (5, core text): the affiliation phrase before the instrument leaves no separator once int_label cuts it out.

Two more formats the rules cover by shape: Blue Owl comma-era labels with no instrument (42 of 452 labels in 2023-03-31, a
few per quarter later), which the comma rule reads as a whole issuer by making the instrument optional (production's
'whole + strip'); and five Blue Owl labels of 2026-06-30 that put the affiliation phrase before the instrument, which the
pipe rule consumes unnamed.

### Look-around

The wrappers' patterns with look-around: BCRED's row-number strip (a look-behind; rewritten as the optional
`(?:\s+\d{1,2})?` after a lazy issuer), Ares' doubled-instrument strip (a look-ahead that deletes text: not a split, and
L3 must rebuild the label, so not loaded), BCRED's JV alternatives (JV rows are not published) and Apollo's 733 pairs
(owner: a test set for L8). The first build compared the old BCRED form with the new one in a pytest (agree on eight, differ
on four); SUPERSEDED in fix round 1: the row number left the patterns (ruling 13), so there is no BCRED rewrite left to
compare. The old-against-new comparison is now `tests/label_split_old_new_cut.sql`, on core text over every context; see fix
rounds 1 and 2 below. **Not compared: an old pattern with look-around cannot run in RE2, so two funds' `issuer_name_strip_re`
are skipped. BCRED's (row-number and JV alternatives): 51,411 of its 51,411 contexts, whose old cut is the generic ' - '
split without the strip. Apollo's (733 brand pairs, a look-ahead): 7,929 of 7,929; its instrument is compared up to the rate
text and its issuer is not (head cut at the printed headings).**

### Tests added

| Test | What it checks | Ceiling and why |
|---|---|---|
| `label_split_one_rule` | every published label fits at most one fund rule; where no fund rule covers the date, the default fits exactly once | 0: a label with two readings is cut by whichever rule is read first |
| `label_split_examples` | each example agrees with the pattern in DuckDB, a must-match example has a non-empty first part, examples on both sides, `valid_from` set, no overlap per fund and format | 0 |
| `baseline_label_split_no_fit` | labels a rule covers by date and no rule fits | 56 (measured on core text, listed above; 51 at the first build) |
| `fund_rule_label_examples` (edited) | skips `label_split` rules (their pattern is in the parameter) | 0 |
| pytest `test_label_split_rules.py` | what the loader accepts and refuses; old and new forms of the BCRED row number; the five wrapper copies load and hold no look-around; the generator changes nothing. False positives: a pipe label does not fit a comma rule and the reverse, a third pipe segment that is not an affiliation, a tail with no instrument word | each case |
| pytest in `test_accepted_rules_generator.py` | a rate regeneration keeps a `label_split` entry | exact |

### What this cannot show

- That a cut is in the right place. A pattern that fits a label does not show the issuer and the instrument are right;
  two cuts can both fit. Every rule is graded `untested`.
- That a label is read by the right format: Blue Owl's comma rule fits every label without a pipe, because its
  instrument is optional.
- The ' - ' cut for BCRED and HPS cannot be checked against a printed instrument cell (one cell is printed); a name that
  holds ' - ' (`Cadence - Southwick, Inc.`) is cut.
- Agreement with the page is not part of this task, and no page was read by a person.

### Build and checks

Full build (`.\warehouse\dbt.ps1 build --threads 2`, 2026-11-27): `PASS=1198 WARN=132 ERROR=0 TOTAL=1330` (before the task:
1,188 / 131 / 0 / 1,319; the one new warning is `baseline_label_split_no_fit`, 51 at the first build, 56 since fix round 1). Python tests: 240 passed (194 before).
`accepted_rules_to_wrappers.py --check` and `label_split_rules_to_wrappers.py --check` report no change. CI fixture build
passed (`warehouse/ci/run_fixture_build.py`; its labels are covered by no fund rule, so the default applies).


**L3 fix round 3 (ruling 22): the dash rules of BCRED and HPS.** Their `label_split` rule no longer cuts at the first ' - ' with no guard (the cut described under `Cadence - Southwick, Inc.` above). It now carries the page rule's guard as data (parameter `cut`: the last separator, an instrument word on the tail, the tail not the end of a company name), one definition shared with the `label_source` rule. Page and label therefore share one heuristic for this cut, so their agreement on it proves less. Counts and cases: section 3, fix round 3.

## 3. Task L3: the label split (`int_label_read`, `int_label_part`, `int_label_outcome`)

### What was built

- **`int_label_read`** (helper, one row per `int_label` row): the core, the rule that reads the label, and the status.
  **Core (controller ruling 13):** the label with the decorations `int_label` TOOK cut out: the row number, the affiliation
  segment with the lead its pattern matches (the pipe; `int_label.affiliation_lead_start`) and the marker phrase, at `int_label`'s positions. A row number `int_label` HELD
  (the page prints it as part of the name) stays in the core. The end of the core is trimmed; nothing else changes.
  Rules are matched to the core in full. `removed` keeps the cut segments as (core_start, len) so a position in the core
  can be carried back to the label.
- **Rule choice.** A fund rule covers a label by date. Exactly one covering rule fits: status `fund`. No fund rule covers
  the date and the global default fits: `default`. Anything else is `unparsed`: no covering rule fits (`no_fit`), two fit
  (`ambiguous`), the core is empty (`empty_core`), the head cannot be cut (`head_not_cut`), or a cut crosses a decoration
  (`part_spans_decoration`). An unparsed label is read as the whole label an issuer through the default rule, graded `untested`.
- **The head (Apollo).** A rule that names a part `head` says the label begins with the headings printed above the
  position. That is the declaration: it is in the rule (a part name), not in SQL, and no model names a fund. The head is cut
  at heading level 1 then level 0 of `int_position_heading` (exact text, followed by white space); what remains is the
  issuer. Level 1 is required. Level 0 is optional: where the brand equals the company the label leaves it out. Where the
  head does not start with the level 1 text, nothing is guessed: `head_not_cut`.
- **`int_label_part`**: one row per (accession, context_id, part, level). Columns `part_start` and `part_end` (not
  `start` and `end`, SQL keywords) are 1-based positions in `int_label.label`, end inclusive. Parts: `issuer`,
  `instrument_text`, `heading_text` (level 1 or 0), `rate_text`, `maturity_text` from the rule's named groups;
  `affiliation_marker`, `row_number`, `marker` from `int_label`'s own positions (a rule's groups of those names are not
  used). Every part has `rule_id` and `grade`. Named groups are read with macro `label_group` (DuckDB needs a constant
  group number, so a case over 1 to 8; `tests/label_split_part_count.sql` fails above 8), and the rule is anchored at both
  ends (`regexp_extract` searches: a lazy group would stop at one character). Positions are found one part after the other
  in the core (first occurrence after the end of the part before) and carried back through `removed`. A part that has a
  decoration cut out of its middle is not a clean cut: the label is read as the whole label an issuer
  (`part_spans_decoration`).
- **`int_label_outcome`**: `split` (an issuer and at least one of `instrument_text`, `heading_text`, `rate_text`,
  `maturity_text`), `issuer_only`, `unparsed`; with `unparsed_reason`, `rule_id`, `grade`, `covering_rule_id`,
  `is_published`. The row number, the affiliation and the marker are decorations: an issuer with decorations only is
  `issuer_only` (my ruling; the brief does not say).
- **How the rebuild is held.** Separators are not rows. A gap is the text between a part's end and the next part's start
  (before the first and after the last too). A label is rebuilt from, in order, each gap then each part. A gap may hold
  white space and the separators the label's rule declares (`separators`); the gap before an `affiliation_marker` may also
  hold the lead of that segment (`affiliation_lead_start` to `affiliation_start - 1`, the pipe), because the lead is cut out with it. The global default declares none.

### Counts (query files in `warehouse/scripts/text`; refreshed in fix round 1, after L2's fix round)

Published positions (labels whose context has a published printed row), `q_l3_outcome_fund.sql`:

| Fund | Labels | split | issuer_only | unparsed |
|---|---:|---:|---:|---:|
| Ares | 21,191 | 21,156 | 0 | 35 |
| BCRED | 15,531 | 1,794 | 13,736 | 1 |
| Blue Owl | 10,527 | 10,478 | 44 | 5 |
| Apollo | 8,024 | 7,835 | 0 | 189 |
| HPS | 8,442 | 344 | 8,093 | 5 |

By quarter: `q_l3_outcome_quarter.sql`. Parts per fund (published): `q_l3_parts_fund.sql`. Ares: issuer 21,191, instrument
21,156, row number 7,278, affiliation 91. BCRED: issuer 15,531, instrument 1,794, row number 6,698, affiliation 3,792.
Blue Owl: issuer 10,527, instrument 10,478, row number 1,046, affiliation 2,689. Apollo: issuer 8,024, heading level 1
7,835, heading level 0 7,714, instrument 7,835, marker 7,593, rate text 7,448, maturity text 7,586
(`q_l3_apollo_cut.sql`). HPS: issuer 8,442, instrument 344, row number 6,030, affiliation 2,424.

**Apollo head cut.** 7,835 of 8,024 published labels are cut at level 1 (7,714 also at level 0; 121 have no level 0 part:
the brand is left out or has no heading). L0 measured the label head equal to heading 1 + heading 0 on 7,418 of 8,034. The
two are not the same measure (L0 compared the whole head with the company cell; L3 needs only the level 1 text as a
prefix and takes the rest as the issuer), so they are not compared.

**Unparsed, published, by reason.** Ares 35 no_fit. BCRED 1 no_fit. Blue Owl 5 no_fit. Apollo 189: 80 head_not_cut, 94 head_brand_not_found, 10 no_fit,
5 part_spans_decoration. HPS 5 no_fit. Total 235 after fix round 2 (141 before it; it was 199 in the first L3 build, before L2's fix round put the patterns
on the core text and consumed the dash after the marker: Apollo part_spans_decoration 63 to 5). L2's own count on the core
text is 56 no_fit (`baseline_label_split_no_fit`); the other 85 are Apollo's 80 head_not_cut and 5 part_spans_decoration.
Ceilings: `label_unparsed_max` per fund (35 / 1 / 5 / 189 / 5) and `baseline_max.int_label_unparsed` 235 in `dbt_project.yml`.

**Unparsed, not published (no ceiling).** Labels whose context has no published printed row (comparatives, subtotals and
other aggregates) are read by the same rules; `q_l3_outcome_fund.sql` (pub=false): Ares 13,946 no_fit, BCRED 7,089 no_fit,
Blue Owl 234 no_fit, Apollo 7,363 head_not_cut and 3,936 no_fit, HPS 703 no_fit. They have no ceiling because the published
basis (AGENTS.md: the public figure is the published positions) is the scope of every other gate, no rule was written for
these labels, and a ceiling on them would only pin a number nobody reads; the published ceilings are what the consumer
depends on.

The unparsed list, by shape, up to five examples each (`q_l3_unparsed_list.sql` for the four non-Apollo funds,
`q_l3_unparsed_apollo.sql` for the head cases, `q_l3_unparsed_apollo_other.sql`, `q_l3_unparsed_spans.sql`):

| Shape | Fund | Examples |
|---|---|---|
| No comma before the instrument | Ares | `Doxim Inc. First lien senior secured loan`; `Sport Maska Inc. First lien senior secured revolving loan 1`; `Phoenix Operating LLC First lien senior secured loan`; `Zeppelin US Buyer Inc. and Providence Equity Partners IX-C L.P. Limited partnership interest`; `MC Accelerate Co-Invest Feeder LP and MC CIF Wealth Management (UK) Ltd. Membership interest` |
| Data dump in the label | Ares | `Gula Buyer Inc. and Gula Co-Invest II, L.P., First lien senior secured loan, 0.0932, SOFR (M), 0.05, 45590, ...` (2025-06-30, 2025-09-30); `Signant Finance One Limited and Bracket Intermediate Holding Corp. , First lien senior secured loan , 63500000 , ...` |
| Issuer only with a comma, or no instrument word | Ares | `Opal Fuels Intermediate HoldCo LLC, and Opal Fuels Inc.`; `Expereo USA, Inc. and Ristretto Bidco B.V.`; `Dundee Eros, LP, Catalog of premier music intellectual property`; `Pegasus Global Enterprise Holdings, LLC, Mekone Blocker Acquisition, Inc. and Mekone Parent, LLC, First lien senior secured revolving`; `Titan BW Borrower L.P. First lien senior secured loan First lien senior secured loan` |
| Instrument with no issuer | Ares | `Limited partnership interests`; `Series C-3 preferred shares` |
| Tab inside the label | BCRED | `NC Ocala Co-Invest Beta, LP - LP Interest \| Aerospace & Defense<tabs>Non-Affiliated Issuer` (1) |
| Affiliation phrase before the instrument: the core has no separator left | Blue Owl | `VCI Asset Holdings LLC \|Non-Affiliated Issuer First lien senior secured loan`; `Vessco Midco Holdings, LLC \|Non-Affiliated Issuer First lien senior secured loan 1`; `Vessco Midco Holdings, LLC \|Non-Affiliated Issuer First lien senior secured loan 2`; `W.A. Kendall and Company, LLC \|Non-Affiliated Issuer First lien senior secured loan`; `W.A. Kendall and Company, LLC \|Non-Affiliated Issuer First lien senior secured revolving loan` |
| Double pipe | HPS | `CG Parent Intermediate Holdings, Inc. - Preferred Stock \| \| Non-Affiliated Issuer`; `Club Car Wash Preferred, LLC - Preferred Stock 1 \| \| Non-Affiliated Issuer`; `Club Car Wash Preferred, LLC - Preferred Stock 2 \| \| Non-Affiliated Issuer`; `Rapid Express Preferred, LLC - Preferred Stock 1 \| \| Non-Affiliated Issuer`; `Rapid Express Preferred, LLC - Preferred Stock 2 \| \| Non-Affiliated Issuer` |
| Head does not start with the printed industry heading (80) | Apollo | `Containers & Packaging Berry Global Vybond Buyer, LLC` under heading `Distributors`; `SemiconducSofware Accela Accela, Inc.` under `Software`; `Electric Equipment International Wire Group IW Buyer LLC` under `Electrical Equipment`; `Health Care Health Care Providers & Services CNSI Acentra Holdings, LLC.` under `Health Care Providers & Services` (the industry text is repeated); `Health Care Health Care Providers & Services Gainwell Gainwell Acquisition Corp. LLC` (the label's own industry text is garbled or differs from the heading) |
| Marker phrase twice, a cut crosses the second (5) | Apollo | `Health Care Technology CNSI Acentra Holdings, LLC. Investment Type Investment Type First Lien Secured Debt - Term Loan ...` (2025-03-31, 2025-06-30); `Health Care Technology MRO Parent Corporation MRO Parent Corporation Investment Type Investment Type First Lien Secured Debt - Delayed Draw ...`, `... - Revolver ...`, `... - Term Loan ...` (2025-06-30) |
| No fit (10) | Apollo | money market fund and bank account labels with no lien phrase (`State Street Institutional US Government Money Market Fund`; `Goldman Sachs Financial Square Government Fund Institutional`; `US BANK GCTS0095`; `State Street Institutional U.S. Government Money Market Fund Opportunity`) |

The Blue Owl five: with the affiliation cut out of the core first, the label has no separator between issuer and instrument
("VCI Asset Holdings LLC  First lien senior secured loan"), and a cut on an instrument word alone would be a guess (L2 fix
round 1 left them unparsed for L6). The Apollo five hold the marker phrase twice; `int_label` cuts the first. Both are
pattern shapes, not the model.

**Labels with " - " (BCRED, HPS; `q_l3_dash.sql`).** BCRED: 1,795 of 15,531 published labels contain " - "; the rule cuts
1,794 of them (the one it does not is the tab label). HPS: 349 of 8,442; cut 344; the five uncut are the double-pipe
labels. The rule is applied as loaded. Whether a " - " inside a name is a cut cannot be settled from the label
("Cadence - Southwick, Inc." is cut: `int_label_split_cases`): L5 compares with the page and L6 handles the exceptions.

### Other cuts listed for L6 (not patched)

- Apollo's 5 labels with the marker phrase twice, and the Blue Owl 5 with the affiliation before the instrument (above).
- Cuts that cannot be settled from the label: a " - " inside a BCRED or HPS name.
- (The Ares comma rule's cut inside a count with commas, listed in the first L3 build, was fixed by L2's fix round: the case
  now asserts issuer "Acme Corp" and the whole phrase. The row numbers the L2 patterns ate are gone with their groups.)

### Controller ruling 13: held numbers (resolved)

A trailing number `int_label` held stays in the core and in the name part. In the first L3 build the L2 patterns ate it
in an unnamed group (7 contexts, rebuild warning 19). L2's fix round removed the groups: `baseline_int_label_part_held_number_outside_name`
is now a plain guard with ceiling 0 (measured 0), and `int_label_part_rebuild` measures 0.

### Fix round 1 changes (L3)

- The lead of the affiliation segment (the pipe) is no longer hard-coded: `int_label.affiliation_lead_start` (the one column
  added to L1's model, from the macro `label_parts`: where the whole match of the seed's affiliation pattern begins) is the
  cut start in `int_label_read` and the lead text allowed in the gap before an affiliation part in the rebuild check. The
  pattern in seed `label_part_pattern` is the data. The cut now starts at the pipe, not at the white space before it; the
  core is the same up to white space, and no outcome changed.
- Unparsed rows are graded `untested` unconditionally (outcome and part), with a test (`int_label_outcome_complete`).
- `int_label_read`, `int_label_part` and `int_label_outcome` are covered by `pytests/test_text_models_no_production.py`
  (`EXTRA_COVERED`); `int_correction_application` is now forbidden too.

### Tests added

| Test | What it checks | Ceiling and why |
|---|---|---|
| `int_label_part_rebuild` | gaps (read from the label) plus part texts rebuild the label; every gap holds only white space, the rule's declared separators and the part's lead | warns above 0, fails above `baseline_max.int_label_part_rebuild` = 0 (measured 0; it was 19 before L2's fix round) |
| `int_label_part_rebuild_cases` | the same check (macro `label_part_rebuild_problems`) on 6 invented labels: a part that drops characters fails, a pipe that is only an affiliation lead passes, a pipe that is no separator fails, a tail fails, a text that is not the label's fails | 0 |
| `int_label_part_cuts` | positions inside the label, text equals the substring, no overlap, rule and grade present, part names, level only on heading_text | 0: a part that does not cut its text out is not a part |
| `int_label_part_key_unique` | one row per (accession, context_id, part, level) | 0 |
| `int_label_outcome_complete` | one outcome per label, an issuer part on every label, an unparsed label is one issuer part with the whole label as text, positions 1 to its length, the default rule and grade untested | 0 |
| `label_split_part_count` | a rule names at most 8 parts | 0: the macro reads groups 1 to 8 |
| `baseline_int_label_unparsed`, `int_label_unparsed_fund_ceiling` | published unparsed labels, total and per fund (var `label_unparsed_max`) | 235, and 35 / 1 / 5 / 189 / 5 (Ares, BCRED, Blue Owl, Apollo, HPS): measured; were 141 and Apollo 95 before fix round 2 |
| `baseline_int_label_part_held_number_outside_name` | held numbers inside a name part | 0: a plain guard |
| `int_label_split_cases` | the real rules on 14 invented labels. False positives: `Common Spirit Health`, `Loan Depot Inc`, `Preferred Apartment Communities` are not cut by a comma rule; a heading text alone does not fit | 0 |
| unit `int_label_read_choice` | rule choice (fund, default, unparsed), core, the affiliation cut from its lead, head cut: both headings, brand left out, no level 1, level 1 not a prefix, level 1 only a word prefix, heading text alone | exact rows |
| unit `int_label_part_cuts_carried` | decorations as parts at `int_label`'s positions, a part carried over a removed marker, the rule's own marker group not used, an empty group makes no row, a cut across a decoration, unparsed, default; rule id and grade on every row | exact rows |
| pytest `test_text_models_no_production.py` | the three models have no path to `stg_holdings`, a `cmp_` model or `int_correction_application`; a synthetic chain is caught | exact |

### What this cannot show

- The rebuild check is true by construction. Gaps are read from the label itself, so gaps plus part texts equal the label
  whenever parts do not overlap and each text is what the label holds at its positions; those two are tested by
  `int_label_part_cuts`. The only check in the rebuild that can fail on its own is the gap check (a part that drops
  characters). It cannot show that a cut is in the right place: two different cuts of one label can both rebuild.
  Every part is graded `untested`.
- That a head cut gives the issuer. The industry and brand texts are the printed headings; the issuer is what is left.
  Agreement of label and page is consistency: the same filer typed both, and no page was read by a person.
- Whether an `issuer_only` label has an instrument no pattern names (BCRED and HPS print the instrument in a cell that
  most labels do not carry).
- Anything about the labels that are not published positions: they are under no ceiling (see above).

### Build and checks

Full build, fix round 1 (`.\warehouse\dbt.ps1 build --threads 2`, 2026-11-27, on L2's fix round 1 at 385f08f5): `PASS=1229 WARN=133 ERROR=0 TOTAL=1362` (L2's fix round: 1228 / 133 / 0 / 1361; the one new test is `int_label_part_rebuild_cases`). The warnings left on the label tests are `baseline_int_label_unparsed` 141 and `baseline_label_split_no_fit` 56; the rebuild test and the held-number guard measure 0. Python tests: 254 passed (253 before, one added). CI fixture build passed (PASS=84).

### Fix round 1 (rulings 13 and 14; the section above describes the first build and is kept as it was)

- **Patterns describe core text only (ruling 13).** No pattern, the default seed or the generator has a group for the row
  number, the affiliation text or the marker, named or unnamed; the loader refuses those part names. A number `int_label`
  held stays in the core and in the issuer ("Pikes Peak CLO 3" is the issuer; cases for BCRED and HPS assert it). The old
  BCRED look-behind row-number pytest is gone with the row number it tested: there is no rewrite left to compare.
- **Tests assert the cut.** Every rule carries `cases` (a core text and the text of every part it names), checked in the
  loader (Python `re`), in pytest and in dbt (`tests/label_split_cases.sql`, RE2). The first run of the loader check caught a
  real defect: Ares' issuer kept a trailing space before " , First lien" (pattern `.+?,`, fixed to `.+?\s*,`).
- **Old against new (`tests/label_split_old_new_cut.sql`, ceiling per reason in `label_split_old_new_max`).** Production's pattern
  in the wrapper copy (hierarchy extract, strip, generic pipe and ' - ' split, in production's order) is run on the core text
  of every context of the fund, and its issuer and instrument are compared with `int_label_part`. Apollo's issuer is not
  compared (its head is cut at the printed headings; the industry placeholder cannot run in RE2); its instrument is, up to the
  rate text. The one old pattern with look-around (BCRED's strip) cannot run in RE2 and is skipped. Differences,
  `q_l2f_old_new_reason.sql`: **Ares 97** `old_cut_inside_a_count` (the old last-comma cut splits "124,300 shares"; the new one
  does not), **Blue Owl 108** `new_instrument_phrase_old_lacked` (Unsecured facility, which the old strip did not list) and **40**
  `old_dash_cut_new_keeps_whole` ("ABF - Specialty finance", "Total controlled/affiliated - equity commitments": the old generic
  split cut at ' - '; the Blue Owl format has no dash cut), **HPS 4** `number_before_dash_kept` ("Navacord ... Inc 2 - Preferred
  Stock": the old strip removed the 2, `int_label` locates a trailing number only). Unexplained: 0. Where the brief names Blue Owl
  comma and Ares last-comma as lookaround rewrites: neither old pattern had look-around (Blue Owl's uses `\b`, Ares' is plain);
  the replaced forms were BCRED's strip (now `int_label`'s) and Ares' doubled-instrument strip (not loaded).
- **Blue Owl comma tightened (ruling 14).** A comma cut needs a real instrument phrase after it: `First/Second lien (senior)
  secured`, `Senior secured | convertible notes | (A-D) preferred`, `Unsecured notes | facility`, `Subordinated floating rate |
  notes | debt`, `Perpetual preferred`, `Preferred stock | equity | units | shares`, `Series X (convertible) preferred | common |
  units`, `Extended Series X warrants`, `Class X common | preferred | units | interests`, `Common units | equity | stock`, `LP | L.P. |
  LLC interest`, `Limited partner interest`, `Specialty finance equity | debt`, `Partnership units`, and `Warrant(s)` only as the whole
  text or followed by `to` or `for`. Cases: "Foo, Senior Holdings LLC", "Bar, Unsecured Creditors Trust", "Baz Capital, Common
  Holdings Inc.", "Qux, Class Action Fund LP", "Acme, Warrants Holdings Corp" are one issuer each. BCRED and HPS whole-or-dash stay as
  they are (ruling 14: a name has no shape to test); each rule's note says so.
- **Pattern-side causes of L3's new unparsed labels.** Apollo `part_spans_decoration` 63 to 5: the dash `int_label`'s marker cut
  leaves ("Investment Type - First Lien") is now consumed between the head and the instrument as an unnamed dash (declared
  separator `-`). The 5 left hold the marker phrase twice ("Investment Type Investment Type"); `int_label` cuts the first, and a
  pattern group for the second would be a marker group (ruling 13): left unparsed for L6. Blue Owl 5 (`VCI Asset Holdings LLC
  |Non-Affiliated Issuer First lien ...`): with the segment cut out the core has no separator, and a cut on an instrument word
  alone is a guess: left unparsed for L6. Ares' count with commas: fixed by a pattern that does not end the instrument text at a
  comma between two digits; L3's case row updated.
- **Counts.** Published unparsed (`q_l3_outcome_fund.sql`): Ares 35, BCRED 1, Blue Owl 5, Apollo 95 (80 `head_not_cut`, 10 `no_fit`, 5
  doubled marker), HPS 5 = 141 (was 35 / 1 / 5 / 153 / 5 = 199). `baseline_label_split_no_fit` (core text) 51 to 56: the five Blue
  Owl labels, which L2 first counted on the full label. L3's `baseline_int_label_part_held_number_outside_name`: 0 rows (ceiling left
  at 7 for the controller). L3's rebuild warning: 19 to 0 (BCRED 8 held numbers, Apollo 11 cases); no case remains.
- **Touched outside L2's files:** `dbt_project.yml` (`label_unparsed_max` Apollo 153 to 95, `int_label_unparsed` 199 to 141, new
  `label_split_old_new_max`, `label_split_no_fit` 51 to 56) and L3's `tests/int_label_split_cases.sql` (the Ares count row now asserts
  issuer "Acme Corp" and the whole phrase). No L3 model was changed. L2's `label_split_one_rule` and `baseline_label_split_no_fit` now run
  on the core text (`int_label_read.core`), as the patterns do.
- **Build.** Full build `PASS=1228 WARN=133 ERROR=0 TOTAL=1361` (L3: 1223 / 135 / 0 / 1358; the two warnings that went are the held-number
  and rebuild tests). 253 pytests. CI fixture passed.
- **What this cannot show.** An old cut and a new cut that agree can both be wrong; a case asserts the cut I believe is right, written
  by the same hand as the pattern. No page was read by a person.

### Fix round 2 (L2)

- **Reasons test their stated cause** (`tests/label_split_old_new_cut.sql`). `old_cut_inside_a_count`: hierarchy branch, a digit-comma-digit
  in the core and in the new instrument text, the old issuer differs. `old_dash_cut_new_keeps_whole`: old cut at ' - ', old has an
  instrument, new none, and the rule in force declares no ' - ' separator. `new_instrument_phrase_old_lacked`: old has no instrument and
  the new instrument text begins with `Unsecured facility`, `Senior convertible notes`, `Series X units`, `Series X  Preferred|Common`
  or `LLC  Interest` (two spaces). `number_before_dash_kept` as before. Everything else is `unexplained`. Ceilings are per fund and
  reason (var `label_split_old_new_max`, keyed by cik): Ares 97 `old_cut_inside_a_count`; Blue Owl 108 `new_instrument_phrase_old_lacked`
  and 40 `old_dash_cut_new_keeps_whole`; HPS 4 `number_before_dash_kept`. **Unexplained: 0** (`q_l2f2_unexplained.sql` lists none); no reason
  was widened.
- **Not compared (look-around).** BCRED's strip: 51,411 of 51,411 contexts; Apollo's strip: 7,929 of 7,929 (issuer not compared, see
  above). Counts by `q_l2f_old_new_reason.sql` (`strip_skipped_contexts`, `all_contexts`).
- **Ares digit-comma guard.** The first cases passed but the guard had a hole the new false positives found: "Acme 1,088,780 units" was cut
  as issuer "Acme 1", instrument "088,780 units". The instrument text now cannot start with a digit or a space, so a comma inside a
  count at the end of the issuer is not the cut. Cases: "Acme Corp 2, First lien senior secured loan" cuts after "Acme Corp 2"; "Foo
  1,2 Holdings, Common stock"; "Foo, Warrant to purchase 1,088,780 units"; no-match: "Acme 1,088,780 units", "Acme, 1,088,780 units". Same
  cases in pytest. The old-against-new counts are unchanged (Ares 97).
- **Blue Owl tail.** Real instrument texts cut by the comma rule that END in a legal-form word (LLC, Inc, Corp, L.P., Ltd, Limited, Holdings,
  Company, Co, plc, S.A., B.V., GmbH, Partners, Trust, Fund): **0** of the cut labels (`q_l2f2_bo_legal_tail.sql`).
  So a guard removes no correct cut and was added: the text after a phrase may be empty or must END in an instrument noun (the last words
  of every cut instrument text, `q_l2f2_bo_last_word.sql`: loan, units, interest(s), stock, notes, equity, facility, warrants, investment, shares;
  plus debt and a tranche letter A-D, "term loan B"). "Foo, Preferred Stock Holdings LLC", "Foo, Common Units Corp", "Foo, Senior Secured
  Capital Inc.", "Foo, Class A Units Holdings Ltd." are one issuer each (cases and pytest). Old-against-new unchanged (108 / 40).
  A limit: a name that ends in an instrument noun after a phrase ("Foo, Common Units Fund Loan") still cuts.
- **Sweep.** Ceiling 51 to 56 and the outcome and fit counts of section 2 refreshed on core text (`q_l2f2_rule_totals.sql`, `q_l2_rule_outcome.sql`):
  Ares comma 18,344 fits, pipe 2,812; Blue Owl pipe 3,377, fit exactly one 10,522, covered but not fit 5; the superseded BCRED look-around
  comparison is marked.

### Fix round 2 (2026-11-28): the head cut lost the front of the issuer (controller ruling 20)

**The cause, found with data before any change** (`q_l3f2_groups.sql`, `q_l3f2_cut_vs_page.sql`, `q_l3f2_remainders.sql`; the page's
issuer cell is read in these diagnostics only, never by a model). The 340 Apollo issuer differences of kind `different`
(published, all quarters, L5 `q_l5_by_fund.sql`) are four groups by the relation of the label issuer to the page issuer. Only
the first is the fault named in the brief:

| Group (before the fix) | Positions | What it is |
|---|---:|---|
| Label issuer is the tail of the page issuer, the lost front equals the brand heading | 47 | **The head cut.** The label prints the brand once and the company name starts with it ("Chemicals Tronox Finance LLC", brand heading `Tronox`, page "Tronox Finance LLC"); the cut took the brand off and left "Finance LLC". Same for "Delivery Hero SE" (left "SE"), "PARS Group LLC", "Apex Group Treasury LLC", "Fertitta Entertainment LLC/NV". Where the label prints the brand twice ("Gainwell Gainwell Acquisition Corp.") the cut is right (2,778 positions) |
| Label ends with the page issuer, has more in front | 97 | The brand the label prints is not the heading text ("Sketchers" against heading "Skechers"; "Astound Broadband, Radiate Holdco, LLC" with a comma), so the level 0 text was not found and only the industry was cut: the brand stayed in the issuer |
| Label holds the page issuer inside | 88 | The label is unparsed (`head_not_cut`, whole label as issuer); not a wrong cut, a listed unparsed label |
| Neither contains the other | 108 | A spelling difference between label and page ("S.à r.l." and "S.a.r.l.", "Parenta" and "Parent"): typed differently; not a split fault |

Where the head starts with the brand heading and one copy follows (4,771 + 181 + 47 positions in `q_l3f2_cut_vs_page.sql`), the cut
is right on all but the 47, and the 47 cannot be told from the rest by shape alone ("Verscend" then "Cotiviti, Inc.", but "Tronox"
then "Finance LLC"). What tells them apart is what is left: the 47 (and the small remainders of `q_l3f2_remainders.sql`) are legal
forms and generic words only ("LLC", "SE", ", Inc.", "Group LLC", "Finance LLC", "Advisory LLC", "Holdings, LLC"); the rows that
agree after the cut hold a name ("Orthrus Ltd", "Cotiviti, Inc.", "Poly-Wood, LLC").

**The stated rule (data, in the rule row: parameter `head_cut`; general SQL in macro `label_head_cut`).**
1. Level 1 (industry heading) is required; case is ignored in the comparison; the label's own text is kept.
2. A level 0 (brand) heading is cut off only if what is left holds a word outside the rule's `not_a_name` list (legal forms and
   generic words: llc, inc, ltd, limited, lp, llp, plc, corp, corporation, co, company, sa, se, nv, bv, ag, gmbh, sas, sasu, l, p, c,
   group, holdings, holding, advisory, finance, software, therapeutics). Otherwise the brand is the start of the legal name and stays in
   the issuer. Each generic word is in the list because it is the whole of a remainder in `q_l3f2_remainders.sql` (and none is a
   remainder that agrees after the cut).
3. A comma after the brand heading is a separator ("Astound Broadband, Radiate Holdco, LLC"); the rule's separators now hold `,`.
4. A brand heading that is printed but is not the start of the text after the industry: no cut is guessed. The label is `unparsed`
   with reason `head_brand_not_found` (whole core as issuer, grade untested, L6 worklist).
The loader (version 12) accepts the optional `head_cut` (word list and cases) only on a rule that names a `head`. The cases run in
dbt (`label_head_cut_cases`, the macro the model uses) and cover each cause group, the brand repeated, a short real name that is
cut, a legal name that starts with a heading word and keeps it, a brand the label does not print, a different industry. No CIK, fund
name or format literal is in a model or macro. The label side still does not read the page.

**Counts after** (`q_l3f2_issuer_vs_page.sql`, Apollo published, 8,024 positions): split 7,835; issuer agrees with the printed issuer on
7,605 of them (page read here only to measure); label issuer still the tail of the page issuer **6** (was 47: "ODA LLC" 4, "Finco
Germany GmbH" 1, "Parent Company, LLC" 1; "ODA", "Finco" and "Parent" are not generic words, and the list stays short on one or two
rows); label has more than the page issuer 36 (was 97; the rest became unparsed); other 188. Unparsed 189 (was 95): 80 head_not_cut, 94
**head_brand_not_found**, 10 no_fit, 5 part_spans_decoration. Other four funds: 35 / 1 / 5 / 5, unchanged (`q_l3_outcome_fund.sql`). The
cost of rule 4: 16 labels that omit the brand entirely and had agreed are unparsed now (inside the 94), against about 80 wrong issuers
that were published (97 labels had a brand text that is not the heading text; 94 after the case-insensitive match).

**Ceilings moved:** `label_unparsed_max` Apollo 95 to 189 and `baseline_max.int_label_unparsed` 141 to 235 (reason above). No other
ceiling moved. Full build `PASS=1288 WARN=134 ERROR=0 TOTAL=1422` (start 1287 / 134 / 0 / 1421; the one new test is
`label_head_cut_cases`); pytest 329 (321 plus eight loader cases); CI fixture passed (PASS=89).

**Downstream (L5, recomputed; no L4 or L5 model or test changed).** `q_l5_by_fund.sql`, `q_l5_totals.sql`, `q_l5_findings.sql`,
`q_l5_latest.sql`: Apollo issuer agree 7,547 to 7,587, differ 475 to 435, `different` 340 to 288, label_longer 15 to 19; held rows
3,194 to 3,131 (issuer 1,485 to 1,445, instrument 1,709 to 1,686); findings 29 (same). Apollo instrument: agree 6,594 to 6,523, differ
1,335 to 1,312 (`different` 91 to 86, punctuation 1,046 to 1,036, label_longer 185 to 177), page_only 85 to 179: the 94 labels now
unparsed give no instrument from the label. At 2026-03-31 Apollo issuer 94.67 to 95.32, instrument 81.49 to 81.37.

**The 1,312 Apollo instrument differences are not caused by this fault.** The head cut does not touch the instrument. Remaining
groups (`q_l3f2_instrument.sql`, counts only, none fixed here): punctuation only 1,036 (the label prints an en dash where the page
prints a hyphen: "First Lien Secured Debt – Term Loan" against "- Term Loan"), label_longer 177 (rate or maturity text left on the
instrument: "Corporate Bond E+53"), different 86 ("...Debt –First Lien Secured D..." and similar), page_longer 10, case only 3.

**Not fixed here (listed):** the 188 `other` split rows (spelling differences between label and page); the six tail cases; the three
broader shapes of the label's own brand text (a different spelling of the brand, "Corporation MRO Parent Corporation") that now fall
under `head_brand_not_found` or stay in the issuer; the dash character in the instrument.

**What this cannot show.** The word list is a stated heuristic. A real company name made only of listed words ("Group Holdings,
LLC" after a brand) keeps the brand in its issuer; "ODA LLC" and the like are still cut wrong. Agreement with the printed issuer cell
is consistency, not correctness: no page was read by a person.

### Fix round 3 (2026-11-28): the known over-cuts listed, the opposite failure, the 94, and the dash guard (controller rulings 21 and 22)

**1. The six known wrong issuers are listed by row.** `tests/baseline_int_label_head_cut_over_cut.sql` returns every published position
whose label was cut at a level 0 (brand) heading although the printed issuer is the brand and the label's issuer put together; ceiling
`baseline_max.int_label_head_cut_over_cut` = 6 (the reason is in `dbt_project.yml`). The six (`q_l3f3_over_cut.sql`): "Relativity" +
"ODA LLC" (4 positions, 2023-03-31 and 2023-06-30), "Delivery Hero" + "Finco Germany GmbH" (2024-03-31), "Transportation Insight" +
"Parent Company, LLC" (2026-06-30). No stated rule tells them from "Verscend" + "Cotiviti, Inc." without reading the page, so they stay
cut and listed, not unparsed. The test reads the page only to count; the label side still does not.

**2. The opposite failure of the `not_a_name` heuristic, stated and tested.** A brand heading that is shorter than the legal name, with a
remainder that holds a word the list does not know, is cut although it begins the name. Invented example, now a rule case marked
`known_wrong` (the case asserts the wrong cut): heading "Smile", label "Media Smile Brands Inc." gives issuer "Brands Inc.". Measured on
real labels (the brand heading is the front of the printed issuer, the remainder is the label's issuer): **6 positions**, the six above;
none of the six has a legal-form-only remainder, all hold an unlisted word ("ODA", "Finco", "Parent"). **The heuristic is untested in
its own right:** its word list is tuned to the remainders measured in `q_l3f2_remainders.sql`, there is no held-out sample, and the
count above is the only real-label check. A real company name made of listed words only keeps its brand in the issuer (the first
failure); a real name with an unlisted word after a brand it begins loses its front (this one).

**3. The cost of `head_brand_not_found`, all 94 positions.** The label's issuer for these is the whole core (industry, brand and
company text together), graded untested; that is weaker than before as a check value: before fix round 2 these labels gave an issuer with
the brand left in it (usually right up to the brand), now they give nothing that can agree with the printed issuer. The page leads for the
published issuer, so no published value changed; L5 shows them as label-longer or different, and 94 Apollo labels check nothing until L6
proposes a rule. Listed in `q_l3f3_brand_not_found.sql` (one row per label) and counted by shape in `q_l3f3_brand_shapes.sql`: 57
positions (50 distinct labels) where the brand heading is absent from the head ("Health Care Technology eResearchTechnology, Inc." under
brand "Clario"), 22 (20) where the first word of the heading is in the head and the rest is spelled differently ("Valor VCI Asset Holdings
2 LLC" under "Valor 2"), 15 (14) where the heading text is in the head but not right after the industry ("Entertainment Chernin
Entertainment Jagex Janus Bidco Limited" under "Jagex"). The 94 stay unparsed (ruling 21).

**4. The dash rules of BCRED and HPS carry the page rule's guard (ruling 22, amending ruling 14).** Their `label_split` rule is now: the
pattern is the whole core (parts: issuer), and a new optional parameter `cut` ({separator, occurrence, instrument_words, tail_is_name}, loader
version 13, the same object as the page rule's `cut`) cuts the issuer at the separator into issuer and instrument only where the tail holds
an instrument word and does not end a company name. The occurrence is **last**, as in the page rule. The words and the tail pattern are one
definition in the generator scripts (`CUT_WORDS`, `TAIL_IS_NAME` in `label_source_rules_to_wrappers.py`, imported by
`label_split_rules_to_wrappers.py`); a pytest (`test_the_dash_guard_is_one_definition_for_the_label_rule_and_the_page_rule`) fails if the two
wrapper rules differ. The general SQL is macro `label_dash_cut` (no fund literal); the loader checks the cases with the same cut function as
the page rule. Cases (all in the rule): "Cadence - Southwick, Inc." is one issuer; "Hercules Borrower, LLC (dba The Vincit Group) - Class A
Units" cuts; "Foo - Mezzanine Tranche", "Foo - Common Cause Inc." and "Foo (Bar - Class A Units)" stay whole; "Box Co-Invest Blocker, LLC -
(BP Alpha Holdings, L.P.) - Class A Units" cuts at the last dash; "Foo - Common Cause" is a KNOWN WRONG CUT (a list word, no legal-form ending).
Which dash (`q_l3f3_two_separators.sql`): BCRED 18 published labels hold two or more separators and **first and last give different cuts on
all 18** ("Box Co-Invest Blocker, LLC - (BP Alpha Holdings, L.P.) - Class C Preferred Units": first gives issuer "Box Co-Invest Blocker, LLC"
and instrument "(BP Alpha Holdings, L.P.) - Class C Preferred Units", which passes the guard but puts the bracketed name in the instrument; last gives the right split); HPS 0.

Labels cut at the dash, published (`q_l3_dash.sql`): BCRED 1,794 of 1,795 to **1,772** of 1,795 (22 refused, plus the tab label);
HPS 344 of 349 to **307** of 349 (37 refused; the five double-pipe labels are unparsed). The old-against-new test
(`label_split_old_new_cut`, over every context of the fund, not only published) moves by two new stated reasons: `old_dash_cut_new_guard_refuses`
(BCRED 284, HPS 95) and `old_first_dash_new_last_dash` (BCRED 30); `number_before_dash_kept` (HPS, ceiling 4) is unchanged; unexplained stays 0.
Ceilings in `label_split_old_new_max`. L5 for the two funds (before / after; `q_l5_by_fund.sql`): issuer agree / differ BCRED
15,369 / 162 to **15,407 / 124**, HPS 8,346 / 96 to **8,383 / 59**; instrument BCRED 1,741 / 29 to **1,758 / 12**, HPS 293 / 5 to **293 / 5**;
held rows 3,131 to 3,039 (issuer 1,445 to 1,370, instrument 1,686 to 1,669); findings 29 (same). Unparsed counts (published) did not move:
35 / 1 / 5 / 189 / 5. **Page and label now share one heuristic for this cut** (the same words, the same tail pattern, the same separator and
occurrence), so their agreement on it proves less: a wrong guard is wrong on both sides.

**5.** `pytests/test_label_split_rules.py` now ends with a newline.

**Tests and build.** Full build `PASS=1296 WARN=135 ERROR=0 TOTAL=1431` (start 1296 / 134 / 0 / 1430; the one new warning is
`baseline_int_label_head_cut_over_cut`, 6); pytest 340 (331 plus nine); CI fixture passed (PASS=91, run before the build). Files touched
outside L3's own: `label_split_cases` and `int_label_split_cases` (they apply the cut), `label_split_old_new_cut` (two reasons),
`readings_loader/wrappers.py` (version 13: `cut`, `known_wrong`), the generator script, the two wrapper copies. No L4 or L5 model, test or
query file was changed.

## 4. Task L4: the page reading (`int_page_name_rule`, `int_page_name_cell`)

**Agreement with the page is consistency, not correctness. No page was read by a person.** Nothing here shows the printed
name is the legal name; a carry from the wrong row is tested only for "has facts, is above, same schedule".

### What was built

- **Rule kind `label_source`** (loader version 10, `readings_loader/wrappers.py`). In a fund's wrapper copy, per table
  signature (`int_page_schedule.table_signature`) and dates: `issuer_column`, `instrument_column` (or null), `carry`
  (`nearest_issuer_row` or `none`), `cut` (null, or `separator` and `instrument_words`), `source_grade`, `cases`. The loader
  refuses a rule whose issuer or instrument column is not a column of its signature, whose carry is not in the closed list,
  that has no dates, that overlaps another rule of the same signature, whose `instrument_words` uses look-around, that has a
  cut and an instrument column, or whose cases do not read as stated. A rule with a cut must have a case it cuts and a case it
  does not. Written by `scripts/text/label_source_rules_to_wrappers.py` (`--check` reports no change).
- **Rules** (13, all `untested`; `q_l4_rules.sql`). Every table signature that holds a published position's printed row has
  exactly one rule by date (`tests/baseline_int_page_name_rule_covers_signature.sql`, measured 0 uncovered). Dates are the first and
  last quarter the signature was seen; an open end where it is printed in the fund's latest filing.

| Fund | Rules | Issuer column | Instrument | Carry | Dates |
|---|---:|---|---|---|---|
| Ares (0001287750) | 1 | company | investment | nearest_issuer_row | 2022-09-30, open |
| BCRED (0001803498) | 5 | investments | none (cut at " - ") | none | 2022-09-30 to 2022-12-31; 2023-03-31 only; 2023-06-30 to 2024-06-30; 2024-09-30 open; 2025-09-30 only (one table, one position, the last column headed with another word) |
| Blue Owl (0001812554) | 4 | company, or portfoliocompany (unfunded table) | investment, or commitmenttype | none | 2023-03-31 to 2024-12-31; 2024-12-31 open (unfunded table); 2025-03-31 to 2025-12-31; 2026-03-31 open |
| Apollo (0001837532) | 2 | industry/company | investmenttype | nearest_issuer_row | 2023-03-31 to 2025-09-30; 2025-12-31 open |
| HPS (0001838126) | 1 | company | none (cut at " - ") | none | 2023-03-31, open |

  Carry is declared only where measured: Ares 59% and Apollo 41% of positions have an empty issuer cell
  (`q_l4_counts.sql`); the other three print an issuer cell on every row. The cut's `instrument_words` (twelve words) were
  measured on the instrument texts the label rule cuts in BCRED and HPS: all but "Southwick, Inc." (37 positions, the
  "Cadence - Southwick, Inc." name) hold one (`q_l4_dash_words.sql`, `q_l4_dash_words_rest.sql`). The list is tuned to those texts:
  untested.
- **`int_page_name_cell`**: one row per published position (63,725 across the five funds: `q_l4_counts.sql`), with
  `issuer_text`, `issuer_row`, `issuer_origin`, `issuer_reason`, `instrument_text`, `instrument_origin`, `instrument_cut`,
  `cell_has_separator`, the refused carry (row and text), `heading_text_0` to `_3` (copied from `int_position_heading`, no
  meaning decided), `rule_id`, `grade`.
- **Footnote marks.** The rule is seed `page_name_mark_pattern`, row `footnote_digit_mark`, pattern `\(\s*\d{1,3}\s*\)` (a
  bracketed number of 1 to 3 digits, white space inside allowed). It is applied to each issuer or instrument cell, then
  white-space runs become one space and the ends are trimmed. Nothing else is removed: no case change, no legal-form stripping.
- **The cut.** It is made only where the label rule cut the cell the same way: the issuer cell, white space collapsed, equals
  the label's core (`int_label_read.core`), the label has an instrument part that the cell ends with, and that part holds an
  instrument word. Then `issuer_text` is the label's issuer part and `instrument_text` its instrument part. Where the cell differs
  from the core, the whole cell is the issuer and the row is listed for task L6.

### Counts (all quarters; `q_l4_counts.sql`)

| Fund | Positions | Own issuer | Carried | No page issuer | Instrument filled |
|---|---:|---:|---:|---:|---:|
| Ares | 21,191 | 8,725 | 12,463 | 3 | 21,182 |
| BCRED | 15,531 | 15,531 | 0 | 0 | 1,768 (cut) |
| Blue Owl | 10,527 | 10,527 | 0 | 0 | 10,527 |
| Apollo | 8,034 | 4,705 | 3,327 | 2 | 8,014 |
| HPS | 8,442 | 8,442 | 0 | 0 | 285 (cut) |

- **No page issuer: 5, each with a reason** (`q_l4_no_issuer.sql`): 4 `carry_from_heading` (Ares 2, Apollo 2) and 1 `no_header` (Ares,
  2023-03-31, the table without a header). Reasons `no_printed_row`, `no_rule`, `no_issuer_cell`: 0. The rule-covers-signature test and
  the completeness test pass.
- **The 4 positions carried from a heading in the first measurement** (`q_l4_carry_heading.sql`): they get no page issuer; the refused
  text is kept beside. Apollo 2026-03-31: row 266 (refused "Primo Brands Corp", heading row 265) and row 1572 (refused "Arctera Holdings
  II, Inc.", row 1571). Ares 2024-12-31: rows 1285 and 1286 (refused "Worldwide Produce Acquisition, LLC and REP WWP Coinvest IV, L.P.",
  row 1284). The label has an issuer for each.
- **Cut rules**: BCRED cut 1,768, label differs 157 (55 hold the separator); HPS cut 285, `guard_refused` 37 (all "Cadence -
  Southwick, Inc."), label differs 72 (22 hold the separator). `separator_not_cut`: 0. The label rule cuts 1,794 BCRED and 344 HPS
  published labels (L3): the page does not cut 26 and 59 of them (BCRED 26 the cell differs; HPS 37 refused by the word guard and 22
  the cell differs).
- **List for task L6** (`q_l4_label_differs.sql`): the 229 rows where a cut rule's cell does not equal the label's core, 77 of them with
  the separator in the cell. Kinds seen: a stale label (the cell names another company), a spelling or punctuation difference
  ("LLC" against "L.L.C.", a trailing comma), an instrument printed in the cell that the label lacks ("Victors CCC Topco, LP - Common
  Equity" against the label "Victors CCC Topco, LP"), an instrument the label spells differently ("LP Interests" against "LP Int"). On
  the 77 the page prints an instrument that is not taken (`instrument_text` empty, the whole cell is the issuer), as the brief says.
- **Footnote marks removed** (`q_l4_marks_removed.sql`, cells of published positions' rows): 50,741 marks, shape `(N)` 30,388 and
  `(NN)` 20,353 (no three-digit mark on a position row). In all cells of the rule columns, positions or not (`q_l4_marks.sql`): 51,131 digit
  marks.
- **Mark shapes the rule does not cover** (`q_l4_marks.sql`, `q_l4_marks_letter.sql`): no lettered footnote mark was found. 167 lettered
  brackets are parts of names or instruments and are kept: "(US)" 87, "(DE)" 7, "(A)" 17, "(E)" 17, "(D)" 13, "(CP)" 7, "(B)" 7, "(UK)" 5,
  "(QP)" 2 and "(DD)" 5 (delayed draw, in an instrument). Two digit-led brackets are instrument text: "(100.00% interest)" and
  "(8.50% interest)". 4,499 "(dba X)", "(fka X)", "(F/K/A X)" and "(d/b/a X)" brackets stay in the issuer. A digit mark printed with
  no space before it ("LP(8)(23)") is removed and leaves no space.
- **N10** (`q_l4_n10.sql`): of 63,720 issuer texts: 0 with no letter, 0 with a footnote mark left, 0 with an affiliation word, 0 empty bracket
  pairs, 0 with doubled or end white space.
- **Parked minor of L3 (a mid-label affiliation cut leaving a stray space)** (`q_l4_core_space.sql`): published cores with two white-space
  characters in a row: Blue Owl 21 (10 after an affiliation cut), HPS 46 (44), BCRED 9, Ares 189, Apollo 7,721 (the filer's own spacing).
  Page values are not affected: this model collapses white space on both sides before comparing. Reported, not fixed.
  **Corrected in the final fix wave (F5, `q_lf_b3_double_space.sql`): the attribution above is wrong.** Of the "Blue Owl 10, HPS 44" only Blue Owl 5
  are made by the affiliation cut; HPS 44 and the other Blue Owl 5 have the doubled space in the filed label itself. Apollo's 7,721 are made by
  the marker cut, not the filer's spacing. No published value carries a doubled space (read 0, corrected 0); 145 held values do. The core keeps
  the space by design (ruling 35 amends ruling 25: it maps back to label positions); it is a recorded limit, not a fix.

### Tests added

| Test | What it checks | Ceiling and why |
|---|---|---|
| `int_page_name_cell_reads_the_printed_cells` (unit) | own issuer with marks removed; carried from the row above that has facts; a heading never becomes the issuer (reason `carry_from_heading`, text kept); "(dba ...)" kept; "(US)" kept; no carry across a schedule; reasons `no_printed_row`, `no_rule`, `no_header`; a rule that has ended | values asserted per row |
| `int_page_name_cell_cuts_only_what_the_label_cut` (unit) | cut where cell and label core agree and an instrument word follows; "Cadence - Southwick, Inc." not cut; label differs: not cut; no separator; separator the label did not cut; a part that is not the cell's tail does not cut | values asserted per row |
| `int_page_name_cell_complete` | one row per published position; no issuer without a reason; no value without rule and grade; no mark left; a cut rebuilds the cell | 0: each is a defect of the model |
| `int_page_name_carry_source` (N3, warn) | a carried issuer comes from a row above, in the same schedule, with tagged facts (read from the filed layer) | 0 (warn, ruling 4); measured 0 after the 4 refused |
| `baseline_int_page_name_rule_covers_signature` | every signature with a published position has exactly one rule by date | 0 (baseline test, so it runs on real data and not in the CI fixture, whose invented funds have no rule yet: task L10): a new header is a change to look at before the quarter is accepted |
| pytest `test_label_source_rules.py` (38) | loader refusals, cases, overlap, the cut on false positives, wrapper copies, generator `--check` | values asserted |
| pytest `test_text_models_no_production.py` | the two new models are covered (`EXTRA_COVERED`) | |

### What this cannot show

- Whether the printed name is the legal name. The page is the filer's rendering; a stale name is a name too.
- A carry from the wrong row that has facts: the rule asks only for the nearest issuer cell above with facts, in the same schedule. Ares
  carried 12,463 and Apollo 3,327; the label starts with the carried text on 98.8% of Ares' (L0, `q_l0_page_label_relation.sql`), which is the
  label agreeing, not a proof.
- Whether the cut is right where the label and the cell agree: both were typed by the filer, and the instrument-word list is tuned to the
  measured instruments. A real instrument with none of the twelve words is left in the issuer; a company name with one would be cut.
- The 77 rows where the cell holds an instrument and the label differs: the page's instrument is not read there (task L6).
- Rules are `untested`: no check accepts a column choice; L5 compares the page with the label.

### Fix round 1 (2026-11-28; the review found fixes: controller ruling 18 and minors)

Where this contradicts the lines above, this wins. The earlier lines about "cut only where the label's core equals the cell",
`label_differs`, `guard_refused` and `separator_not_cut` describe the first version.

1. **The cut reads the cell alone** (ruling 18). `int_page_name_cell` no longer reads `int_label_read` or `int_label_part`. The
   rule's `cut` parameter now has four keys: `separator` (a literal), `occurrence` (`last`: "A - (B) - Class A Units" is issuer
   "A - (B)", the label rule's first-separator cut gives the wrong issuer there; 18 BCRED cells hold two separators, q_l4f_tails.sql), `instrument_words`
   (the same twelve) and `tail_is_name` (a legal-form ending or an unmatched closing bracket). Loader version 11; the cases of a cut rule now
   state the held `tail` and the `refusal`, and the loader requires a cut case, one refused for each reason and one with no separator.
   `instrument_cut` is now `cut`, `refused` or `no_separator`; `label_differs`, `guard_refused` and `separator_not_cut` are gone.
   Rules regenerated by script (LF, `--check` clean). Counts (`q_l4_counts.sql`): BCRED cut 1,801 (was 1,768), refused 22; HPS cut 307
   (was 285), refused 37; separator-free cells 13,708 and 8,098. The 55 + 22 = 77 positions the first version left uncut because the label
   differed are now cut (`q_l4f_cut_totals.sql`, listed by eye in `q_l4f_newly_cut.sql`, which also holds label spelling differences: it
   compares the head and tail with the label core). The 22 BCRED cuts the first version made at a separator inside a bracket are now refused.
2. **A refused cut keeps its tail.** Columns `cut_refusal` (`empty_part`, `no_instrument_word`, `tail_is_name`) and `cell_instrument_tail`,
   beside the field; the issuer is the whole cell. 59 refused positions, every one with a tail (`q_l4f_refused.sql`): HPS 37 `no_instrument_word`
   ("Cadence - Southwick, Inc.", tail "Southwick, Inc."), BCRED 22 `tail_is_name` (two cells, 11 positions each, "GSO DL Co-Invest EIS LP (EIS
   Acquisition Holdings, LP - Class A Common Units)" and a second of the same shape; held tail "Class A Common Units)"). Test
   `int_page_name_cell_complete` checks that a refused row has its tail and reason and that the tail is the end of the cell.
3. **Guard counter-examples and ceilings.** Ceiling `baseline_int_page_name_cell_cut_refused` = 59, the measured count (37 + 22; the guard
   refused 37 before). Cases and unit test: "Foo - Common Cause Inc." (a list word, legal-form tail) is refused `tail_is_name`; "Foo (Bar - Class A
   Units)" refused; "Foo - Mezzanine Tranche" (an instrument with none of the list words) stays in the issuer with the tail held; "Cadence -
   Southwick, Inc." refused. **Known wrong cut (a limit):** "Foo - Common Cause", a company name with a list word that does not end in a legal
   form, is cut (issuer "Foo", instrument "Common Cause"); the guard cannot refuse it. The 77 newly cut texts were read by eye
   (`q_l4f_newly_cut.sql`): none is a company name. The tails after the last separator in the raw cells (`q_l4f_tails.sql`) include no real
   instrument ending in a legal-form word.
4. **Footnote marks.** The mark rule now removes only marks that END the text: seed row `footnote_digit_mark_trailing`,
   `(?:\s*\(\s*\d{1,3}\s*\))+\s*$`, applied to each cell and, for a cut rule, to the head and the tail separately (so "720 East CLO V Ltd (5)(7)
   - Class E" loses the marks that end its head). A digit bracket inside a name stays ("Fund (2) Holdings LLC": unit test). The older row
   `footnote_digit_mark` (any position) stays for task L5's `name_norm`, unchanged. Measured on the issuer and instrument cells of published
   positions' rows (`q_l4f_marks.sql`; 8,256 Blue Owl, 1,423 BCRED, 6,013 Ares and 8,442 HPS cells hold a mark; Apollo none): marks that are not at the
   end of the cell: 286 cells, all HPS, all before the separator (the end of a head: now removed as such); marks that follow a word with no
   space ("LP(8)(23)"): Blue Owl 5,029 cells, BCRED 6, HPS 28; cells where the mark is the only text: 0 (a cell that is only marks has the shape
   footnote_mark and is dropped before). Digit brackets left in the output text: 0 (`q_l4f_marks_left.sql`). Test
   `baseline_int_page_name_cell_mark_inside_text`, ceiling 0 (a rise is a bracket the rule cannot reach, or a number in a name).
5. **The dba/fka pytest** now has a real case: every cut fund's rule carries "Hercules Borrower, LLC (dba The Vincit Group) - Class A Units",
   cut to issuer "Hercules Borrower, LLC (dba The Vincit Group)" and instrument "Class A Units" (asserted by the loader and by pytest).
6. **The coverage test is true by construction today** (the 13 rules were written from the signatures that exist): it guards only a new
   signature, or one that returns after its rule's end date; it does not show a column choice is right. Said in the header of
   `baseline_int_page_name_rule_covers_signature.sql`; likewise the first six checks of `int_page_name_cell_complete`.
7. **Carried issuers from a total row** (`q_l4f_carry_total.sql`, `q_l4f_carry_total_own.sql`, `q_l4f_carry_source_role.sql`): of 12,463 Ares and
   3,327 Apollo carried issuers, 0 start with Total or Subtotal (9 Ares texts hold the word inside a name: "Total Power Limited"); 0 own issuers do. Two
   Apollo carried issuers come from a row that is not the printed row of any role-position context ("Janus Bidco Limited", row 655, 6 facts,
   first lien term loan: a position row, not a total). Count above 0 for the total test: none, so no refusal rule; the check is a problem in
   `int_page_name_carry_source` (warn, ceiling 0) so a rise shows.
8. **L5 numbers** moved by item 1 (section 5 updated; no L5 model, test or query file edited): see the end of section 5.

## 5. Task L5: the name read (`int_text_name_read`, `int_text_name_held`, `int_text_name_finding`, `int_text_name_agreement`)

Run 2026-11-28 on the five funds, all quarters, published positions. Fund keys below are the last four digits of the CIK: 2554 Blue Owl,
3498 BCRED, 7532 Apollo, 7750 Ares, 8126 HPS. Agreement between the page and the label is consistency, not correctness: both are typed by the
same filer and no page was read by a person.

> **L3 fix round 2 (2026-11-28) moved the Apollo rows of this section** (the label split lost the front of the issuer on 47 positions, and 94 labels whose brand the label does not repeat are now unparsed, see section 3 'Fix round 2'): issuer agree 7,547 to 7,587, differ 475 to 435, different 340 to 288; instrument agree 6,594 to 6,523, differ 1,335 to 1,312, page_only 85 to 179 (94 unparsed labels give no instrument); held 3,194 to 3,131; findings 29 (same). The other four funds did not move. No L4 or L5 model, test or query file was changed; the files read are q_l5_by_fund.sql, q_l5_totals.sql, q_l5_findings.sql, q_l5_latest.sql, q_l5_label_instrument_only.sql and q_l5_changed.sql. Text below this note that quotes the earlier Apollo numbers (the 340 and the examples) is the state before the fix.

> **L3 fix round 3 (2026-11-28, controller ruling 22) moved the BCRED and HPS rows of this section.** The label rule of the two dash funds now cuts with the same guard as the page rule (section 3, fix round 3): issuer agree / differ BCRED 15,369 / 162 to 15,407 / 124, HPS 8,346 / 96 to 8,383 / 59; instrument BCRED 1,741 / 29 to 1,758 / 12, HPS 293 / 5 (same); held 3,131 to 3,039; findings 29 (same). **Page and label now share one heuristic for this cut (the same words, tail pattern, separator and occurrence), so their agreement on it proves less than before.** Files read: `q_l5_by_fund.sql`, `q_l5_totals.sql`, `q_l5_findings.sql`, `q_l5_latest.sql`, `q_l5_label_instrument_only.sql`; no L4 or L5 model, test or query file was changed. Section 4's numbers (the page side) did not move. The sentences below that quote the upstream fault of "Cadence - Southwick, Inc." describe the state before this fix.

### What was built
- `int_text_name_read`: one row per (accession, context_id, part, level). Parts `issuer` and `instrument_text` from two sources, the page first;
  the label-only parts (heading_text, rate_text, maturity_text, affiliation_marker, row_number, marker) carried through with source `label`.
  Columns: value, source, rule_id, grade, status (agree, differ, page_only, label_only), difference_kind, other_value, other_rule_id, is_published.
- `int_text_name_held`: the label value where it differs from the published page value (one row per disagreement, both rule ids, difference_kind).
- `int_text_name_finding`: one finding per fund, constraint (N4 issuer, N5 instrument), page rule key and label rule key; id = first 16 hex of
  md5(cik | constraint | page rule key | label rule key). The keys hash what a rule reads (the page rule: table signature, columns, carry,
  separator; the label rule: pattern and part names), not rule_id, which changes with evidence and dates. Positions, kinds, three example keys.
- `int_text_name_agreement`: per fund, quarter and part: compared, agree, share, kinds, previous share, the fall in points, `changed` (fall over 2).
- Macro `name_agree.sql` (`name_norm`, `name_difference`): the one definition of "agree".

### The agree definition (stated once)
Both texts have footnote marks removed (seed `page_name_mark_pattern`) and white-space runs made one space, ends trimmed. The label side is the
label's issuer or instrument part; a label read as a whole (unparsed) is taken as its core, the label without row number, affiliation text and
marker. Then: equal is `agree`. Anything else is a disagreement, kept and classified, never excused: `case_only` (equal ignoring case),
`punctuation_only` (equal ignoring case, punctuation and spacing), `label_longer` (the page text is a prefix of the label's), `page_longer`
(the label's is a prefix of the page's), `different`. No pass mark: shares are reported. Nothing from `int_page_name_cell` is read except
issuer_text, instrument_text, rule_id and grade (controller ruling 18).

### Counts (`q_l5_by_fund.sql`, `q_l5_totals.sql`)
Published positions 63,725 (one issuer row each; 0 with no issuer from either source: `int_text_name_issuer_every_position`). No duplicate keys.

| Fund | Part | Positions | Page source | Label source | Agree | Differ | case | punct | label_longer | page_longer | different | page_only | label_only |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2554 | issuer | 10,527 | 10,527 | 0 | 10,448 | 79 | 0 | 48 | 8 | 1 | 22 | 0 | 0 |
| 3498 | issuer | 15,531 | 15,531 | 0 | 15,407 | 124 | 10 | 50 | 7 | 15 | 42 | 0 | 0 |
| 7532 | issuer | 8,034 | 8,032 | 2 | 7,587 | 435 | 20 | 106 | 19 | 2 | 288 | 10 | 2 |
| 7750 | issuer | 21,191 | 21,188 | 3 | 20,515 | 673 | 15 | 361 | 44 | 119 | 134 | 0 | 3 |
| 8126 | issuer | 8,442 | 8,442 | 0 | 8,383 | 59 | 17 | 17 | 12 | 4 | 9 | 0 | 0 |
| 2554 | instrument | 10,527 | 10,527 | 0 | 10,466 | 12 | 2 | 0 | 0 | 0 | 10 | 49 | 0 |
| 3498 | instrument | 1,801 | 1,801 | 0 | 1,758 | 12 | 0 | 1 | 1 | 1 | 9 | 31 | 0 |
| 7532 | instrument | 8,014 | 8,014 | 0 | 6,523 | 1,312 | 3 | 1,036 | 177 | 10 | 86 | 179 | 0 |
| 7750 | instrument | 21,191 | 21,182 | 9 | 20,819 | 328 | 17 | 13 | 4 | 7 | 287 | 35 | 9 |
| 8126 | instrument | 307 | 307 | 0 | 293 | 5 | 0 | 1 | 0 | 0 | 4 | 9 | 0 |

(Fix round 1, ruling 19: the BCRED and HPS instrument rows above are after the label's instrument was withheld: BCRED 1,825 to 1,801 rows
(24 label-only rows gone), HPS 353 to 307 (46 gone). They are held in `int_text_name_withheld`. All other cells are unchanged.)

Grades (issuer and instrument together): checked = agree rows (every page rule in the data is graded untested, so no value keeps
matches_few_rows or owner yet); every other row is untested. Held rows 3,039 (issuer 1,370, instrument 1,669; were 3,131, 1,445, 1,686 before L3 fix round 3, and 3,194, 1,485, 1,709 before L3 fix round 2, and 3,159, 1,484, 1,675 before L4 fix round 1); findings 29 (were 26) over those 3,194
positions, each held row in exactly one (`q_l5_findings.sql`: Blue Owl 5+2, BCRED 5+3, Apollo 4+2, Ares 3+2, HPS 2+1). Agreement at 2026-03-31
(`q_l5_latest.sql`): issuer 98.96 (Blue Owl), 100.00 (BCRED), 95.32 (Apollo), 97.32 (Ares), 98.77 (HPS); instrument 99.65, 100.00, 81.37, 98.38, 98.28 (BCRED and HPS issuer were 99.69 and 98.40, BCRED instrument 99.13, before L3 fix round 3; Apollo were 94.67 and 81.49 before L3 fix round 2).
Since L4 fix round 1 the BCRED and HPS cut rows come from the cell alone (ruling 18), so they no longer agree with the label by construction; the
agree and differ counts above are the compared ones (section 4 fix round 1 and the end of this section).

### Gap against the brief's 646
SUPERSEDED by "Fix round 1, item 3" at the end of this section, which gives the basis of the plan's 646 and the comparison per fund. The
earlier text here said the gap was "explained only in part" and that Blue Owl "fell as expected" to 79; both were wrong (the plan counted
something else, and the 79 includes 48 punctuation-only rows).

### Examples of `different` (issuer, five per fund; `q_l5_different_examples.sql`; more kinds in `q_l5_examples.sql`)
- Blue Owl: page "Engage Debtco Ltd." label "Engage Debtco Limited"; "Phoenix Newco, Inc. (dba Parexel)" against "Parexel International, Inc. (dba Parexel)"; "Adenza Group, Inc." against "AxiomSL Group, Inc." (2023-03-31).
- BCRED: "Athenahealth, Inc." against "Minerva Merger Sub, Inc."; "Gulf Stream Meridian 1, Ltd." against "Gulf Stream Meridian 5, Ltd."; "MRI Software, LLC" against "Mitnick Purchaser, Inc." (2022-09-30).
- Apollo: "Smile Brands Inc." against "Inc."; "Relativity ODA LLC" against "ODA LLC"; "Fertitta Entertainment LLC/NV" against "LLC/NV" (the label cut loses the head: an L6 worklist item).
- Ares: "Alcami Corporation and ACM Note Holdings, LLC" against "... and ACM Holdings I, LLC"; "SM Holdco, LLC" against "SM Holdco, Inc." (2022-12-31 and 2023-03-31).
- HPS: "NP Kaba Megersub, Inc." against "Pareto Health Intermediate Holdings, Inc." (2026-03-31); "Global Service GmbH" against "Global Gruppe GmbH".
Which side is right is not decided here. In several the label names an older or different entity of the same position.

### The "changed" signal (`q_l5_changed.sql`; a listed measurement, no test fails on it)
Eleven fund-quarter-parts fell by over 2 points (three new after L4 fix round 1: BCRED 2024-06-30 instrument 8.1, BCRED 2024-09-30 instrument 4.4, HPS 2025-09-30 instrument 3.6; the cut rows are now compared) against the previous quarter: Ares 2023-03-31 issuer (2.0), 2025-09-30 issuer (3.3) and instrument
(2.3), 2026-06-30 issuer (7.0); BCRED 2025-09-30 issuer (2.1); Apollo 2023-06-30 instrument (5.4), 2024-03-31 issuer (5.5), 2024-06-30 instrument
(32.8: 62.9 percent, a label format change the Apollo rule did not follow, not examined further here).

### Instruments from the label only (`q_l5_label_instrument_only.sql`; refreshed after L4 fix round 1)
SUPERSEDED for BCRED and HPS by L5 fix round 1 item 1: their label instruments are now withheld, not published (see the end of this section).
Ares keeps 9 label-sourced instruments (its page rule has an instrument column). The text below is the state before the fix.
BCRED 24 (was 26), HPS 46 (was 59), Ares 9 instrument values come from the label because the page read none. 59 of the 79 (BCRED 22, HPS 37) sit
on a cell that holds the rule's separator where the cut was refused (BCRED 22 with the separator inside a bracket, HPS 37 "Cadence - Southwick, Inc.");
the text after the separator is held in `int_page_name_cell.cell_instrument_tail`. The published value is the label's, source `label`, grade
untested. L5's models are not changed: they read `issuer_text` and `instrument_text` of the page, and the page now cuts from the cell alone.

### What moved after controller ruling 18 (L4 fix round 1; L5 models and tests unchanged)
- BCRED and HPS cut rows are read from the cell alone and compared with the label. Issuer agree / differ: BCRED 15,376 / 155 to 15,369 / 162,
  HPS 8,340 / 102 to 8,346 / 96. Instrument rows: BCRED 1,794 to 1,825 (page 1,768 to 1,801, label-only 26 to 24, agree 1,768 to 1,741, differ 0 to 29);
  HPS 344 to 353 (page 285 to 307, label-only 59 to 46, agree 285 to 293, differ 0 to 5).
- Held rows 3,159 to 3,194, findings 26 to 29 (BCRED 6 to 5 issuer plus 3 instrument, HPS 2 to 2 plus 1). The changed-signal list has 11 entries (was 8).
- Files of L5 touched: only this section's numbers in this file (`docs/baseline_text_label_2026-11-27.md` section 5). No L5 model, test or query
  file was edited. L5 models and tests were rebuilt (`int_text_name_read+`) and pass; `int_text_name_read_complete` had failed on the stale
  table before the rebuild (26,026 rows), as a stale-build artefact.

### Tests added
| Test | What it checks | Ceiling and why |
|---|---|---|
| `int_text_name_read_agree_definition` (unit) | row number, affiliation text, footnote mark, white space agree; case is a `case_only` disagreement; punctuation, both prefix kinds, two companies and a shared first word are disagreements; label-only and matches_few_rows grade | values asserted |
| `int_text_name_read_page_has_value_label_has_none` (unit) | page_only, label_only, instrument different | values asserted |
| `int_text_name_finding_groups_by_rule_key` (unit) | rule rows differing only in id share a finding; constraint, label rule and fund separate findings; example keys sorted | values asserted |
| `int_text_name_read_complete` | one row per key; source page has a page rule, source label a label rule; value not empty; status, source, kind and grade consistent | 0 |
| `int_text_name_issuer_every_position` (N2, warn) | every published position has an issuer | 0, measured 0 |
| `int_text_name_held_finding_complete` | every disagreement has exactly one held row; held rows and finding positions add up | 0 |
| `int_text_name_finding_ids_stable` | id = md5 of its key; unique; one id per group | 0 |
| pytest `test_text_models_no_production.py` | four new models listed in `EXTRA_COVERED` | |

### What this cannot show
- Which side is right. Both the page and the label were typed by the same filer; where they agree both could be wrong the same way (a stale
  name carried into both), and where they differ one could be a newer name than the other.
- That `punctuation_only` also covers a spacing difference, and that case and punctuation together count as punctuation_only.
- Labels with a stray pipe or doubled space left by parked L3 minor (b): HPS "Club Car Wash ... Preferred Stock 2 |" appears as `label_longer`.
- Agreement of the cut rows (BCRED, HPS) is no longer by construction since L4 fix round 1: the page cut reads the cell alone and the label is compared with it.
- No page was read by a person.

### Fix round 1 (L5, 2026-11-28; base ec82aa3e)
Agreement is consistency, not correctness; no page was read by a person. Where this subsection and the text above differ, this subsection holds.

**Item 1, ruling 19 (owner Q8): the label's instrument is not published where the page rule has no instrument column.**
Driven by `int_page_name_rule.instrument_column is null` for the rule that read the position, not by a fund (macro `name_two_source`). The label's
instrument is held in the new model `int_text_name_withheld` (value, label rule, page rule, `cell_tail` from `int_page_name_cell.cell_instrument_tail`,
`tail_equals_label`); it is not a disagreement (the page has no value), so it has no finding and is not in `int_text_name_held`. A position that no
page rule read keeps the label fallback; funds with an instrument column keep it (Ares 9 label-sourced instruments, unchanged).
Rows changed (`q_l5f_withheld.sql`): BCRED 24 and HPS 46 label-sourced instruments are no longer published (70 rows; they were exactly L4's 24 and 46).
22 of the 24 BCRED and 37 of the 46 HPS carry a held cell tail, and each of those tails equals the label's instrument. The other 2 and 9 have no
refused cut: the cell prints no separator text at all, and the label's instrument is held without a tail. Test: `int_text_name_withheld_complete` (0).

**Item 2: `checked` is not circular.** `checked` means the page reading equals the label's part. That is informative only if the page reading cannot
see the label. Evidence: (a) pytest `test_page_name_cell_does_not_read_the_label`: `int_page_name_cell` and `int_page_name_rule` have no label model among
their ancestors, directly or through macros (with a false-positive guard that the detector does find the label models behind `int_text_name_read`);
(b) `q_l5f_checked_independent.sql`: on the page-cut rows the page and label disagree in some places, so the cut does not copy the label. BCRED instrument
1,770 cut rows compared, 1,741 agree, 29 differ; BCRED issuer 1,801, 1,761, 40; HPS instrument 298, 293, 5; HPS issuer 307, 291, 16.
Counts after the fix round (`q_l5_by_fund.sql`; the issuer and instrument agree / differ and grade counts per fund; checked = agree; every other row
untested; no row is `matches_few_rows` or `owner` because every page rule is graded untested):

| Fund | Part | Agree (= checked) | Differ | Other grade rows (untested) |
|---|---|---|---|---|
| 2554 | issuer | 10,448 | 79 | 79 |
| 3498 | issuer | 15,369 | 162 | 162 |
| 7532 | issuer | 7,587 | 435 | 447 |
| 7750 | issuer | 20,515 | 673 | 676 |
| 8126 | issuer | 8,346 | 96 | 96 |
| 2554 | instrument | 10,466 | 12 | 61 |
| 3498 | instrument | 1,741 | 29 | 60 |
| 7532 | instrument | 6,523 | 1,312 | 1,491 |
| 7750 | instrument | 20,819 | 328 | 372 |
| 8126 | instrument | 293 | 5 | 14 |

(untested = differ + page_only + label_only.) Held rows 3,131 (issuer 1,445, instrument 1,686), findings 29, unchanged by this round.

**Item 3: the basis of the plan's 646.** The plan counted "printed issuer, lowercased and stripped to letters and digits, NOT found as a substring of the
whole label" (`q_l0_constraints.sql`), all quarters. Recomputed on today's page values against the label as filed (`q_l5f_plan_basis.sql`) it gives
Blue Owl 220 (the plan's number exactly), Ares 208 (plan 209), Apollo 92 (102), BCRED 57 (93), HPS 13 (22). So the plan's figure is reproduced for the
funds whose page read has not changed; BCRED and HPS fell because L4 now cuts the dash text out of the issuer. The comparable L5 figure is
`different` + `page_longer`; it counts more, because a label whose issuer part is a shorter or longer cut of the printed name still contains the printed
name as a substring and the plan's test could not see it.

| Fund | Plan | Plan measure now (label as filed) | L5 different + page_longer | of which different | All L5 disagreements |
|---|---|---|---|---|---|
| Ares 7750 | 209 | 208 | 253 | 134 | 673 |
| BCRED 3498 | 93 | 57 | 97 | 42 | 162 |
| Blue Owl 2554 | 220 (199 relabelled) | 220 as filed; 22 after relabels | 23 | 22 | 79 |
| Apollo 7532 | 102 | 92 | 290 (342 before L3 fix round 2) | 288 | 435 |
| HPS 8126 | 22 | 13 | 50 (64 before L4 and L3 rounds, 47 of them page_longer) | 9 | 96 |

Blue Owl: the relabels remove 198 of the plan's 220, leaving 22 of the plan's kind (`different` 22). The 79 all-disagreement figure includes 48
punctuation-only rows and 8 label_longer; it is not a like-for-like fall from 220.
Apollo (largest gap, 102 against 342 before L3's fix, 290 now; `q_l5f_apollo_groups.sql`): 177 are labels read as a whole because the split could
not read them (94 `head_brand_not_found`, 78 `head_not_cut`, 5 `part_spans_decoration`); the printed name is a substring of that whole label, so the plan's test
could not count them. 27 are a label issuer with extra front text (the printed name is the end of it; also invisible to the plan), 6 the front of the
issuer lost in the label cut (Finco Germany GmbH), 2 the end lost (Gainwell Acquisition), and 78 spelled differently (the plan-comparable kind).
After removing the 204 the plan could not count, 86 remain against the plan's 102 (92 by the plan's own measure now). The cause is mostly the label split
(an upstream fault, L6 worklist), not disagreeing names; the 78 spelling differences are real disagreements between the page and the label.
HPS (22 against 50, of which 41 `page_longer`; `q_l5f_hps_groups.sql`, `q_l5f_hps_small.sql`): 37 rows (18 positions over quarters) are
"Cadence - Southwick, Inc.": the page refuses the cut (`no_instrument_word`) and prints the whole name as the issuer; the label split cuts the same cell
at the dash and gives "Cadence". This is an UPSTREAM FAULT in the label split rule (its dash cut has no instrument-word guard, the page cut has one); not
fixed here. 4 rows are "Aspen Dental Management Inc. (ADMI Corp)" against the label "Aspen Dental Management Inc.": a real disagreement (the page prints a
bracket the label lacks); not the parked stray-space item. The other 9 are `different` (for example "Global Service GmbH" against "Chartis Group LLC/The"):
real disagreements between the two sources. None of the 50 is the stray-space item.

**Item 4: one definition of a footnote mark.** `name_norm` now takes the pattern from the seed row `footnote_digit_mark_trailing` through the macro
`name_mark_pattern()`, on both sides; the older any-position row is no longer used by L5. A bracket inside a name ("Fund (2) Holdings LLC") is kept in the
published value on both sides and cannot make the page and the label agree. Unit cases x1 (the bracket is kept and agrees) and x2 (page "Fund Holdings
LLC" against label "Fund (2) Holdings LLC": `different`). Count changes: none (every agree, differ, held and finding count is the same as before the change).

**Item 5: finding ids.** `int_text_name_finding_ids_stable` is structural: it recomputes the id formula, so it shows the id is that function of the group's
columns and one to one with the group. The evidence that rule rows differing only in id, evidence or dates share one key is the unit test
`int_text_name_finding_groups_by_rule_key`. New test `int_text_name_finding_keys` (ceiling 0): no held row takes the raw-rule-id fallback of
the `coalesce` in `int_text_name_finding` (page rule id absent from `int_page_name_rule`, or label rule id absent from the label_split rules and the default).
Measured 0, so no stable key had to be made for fallback rows.

**Item 6: fan-out.** The same test checks that a page rule id occurs once in `int_page_name_rule` and a label rule id once in the key source (label_split
rows plus the default, and no rule id is both): 0 duplicates. Positions in findings add up to the held rows (3,131 = 3,131).

**Item 7: the "changed" signal.** The threshold is a var, `name_agreement_drop_points` = 2 (dbt_project.yml, with the reason: the plan's figure, not calibrated).
The previous quarter is the quarter end three months earlier of the same fund and part (`last_day(report_date - 3 months)`), not the previous row present.
If that quarter is missing, `prev_share_agree` is null and `changed` is false: a missing quarter is never bridged and a large fall across it is not signalled
(documented in the model). Unit test `int_text_name_agreement_changed_signal`: a fall of exactly 2.0 is not changed, 2.1 is changed, a missing previous
quarter is not changed, a rise of 2.1 is not changed. The list (`q_l5_changed.sql`) still has 11 entries (no quarter is missing in the data).

**Item 8: white space, an open owner question.** `name_norm` still makes runs of white space one space, on both sides ("as printed" against collapsing).
Count of published values it changes (`q_l5f_whitespace.sql`): 112 label parts of issuer or instrument text on published positions contain a run of two
or more white-space characters, a tab or a line break; 0 page issuer cells (the cell table the page model reads holds none). If the owner wants "as printed",
those 112 label values would keep the spaces and would then differ from the page's collapsed text. Left as it is.

New or changed tests: units `int_text_name_read_agree_definition` (cases x1, x2), `int_text_name_read_page_has_value_label_has_none` (cases u4, w1, w2),
`int_text_name_withheld_by_rule_row`, `int_text_name_agreement_changed_signal`; data tests `int_text_name_withheld_complete`, `int_text_name_finding_keys`;
pytest `test_page_name_cell_does_not_read_the_label` and its false-positive guard.
What this cannot show, in addition: a withheld instrument is not shown to be wrong, only not published; and whether the page's name or the label's is
correct in the 78 Apollo and 9 HPS spelling differences.

## 6. Task L6, part A: the residue (worklist, bundles, proposal contract, acceptance checks)

Part A only: the worklist, the bundles, the prompt and reply schema, the checks, and a dry run of the whole chain on FIXTURE proposals. No model or API call
was made. Part B (the paid run) is run by the controller with the commands in the task report. The rate chain (slice R) is extended by a parameter
(`--kind name`), not copied: same scripts, same order (bundles, proposals, seeds, verdicts, wrappers), new models for the name units.

Agreement with the page, the label, production or a correction is consistency, not correctness. A rule the checks accept is a rule that fits and agrees
with the printed page on the rows of its own unit; no page was read by a person.

### 6.1 The worklist (`int_text_name_worklist`)

One row per unit. A unit is what one proposal, or one listing, is about. `unit_key` is the first 16 hex characters of the md5 of the sorted keys (kind,
fund, key a, key b, family), the same on every build (unit test `int_text_name_unit_member_keys_and_scope` fixes two keys; data test
`int_text_name_worklist_keys`, ceiling 0). Counts by `scripts/text/q_l6_worklist.sql`, 2026-11-28, build base 3ac53864:

| Kind | Units | Positions | By fund | Does a rule proposal make sense? |
|---|---:|---:|---|---|
| `label_unparsed`, reason `no_fit` | 8 | 56 | Ares 3 units (35 positions), Blue Owl 2 (5), Apollo 1 (10), BCRED 1 (1), HPS 1 (5) | YES: a `label_split` rule. The only proposable units. |
| `label_unparsed`, reason `head_not_cut` | 1 | 80 | Apollo | No (listing). A fund rule covers the date and also fits the label; a second rule that fits would make it ambiguous. Only a change to the Apollo head rule reads these. |
| `label_unparsed`, reason `head_brand_not_found` | 1 | 94 | Apollo | No (listing), same reason. The 94 are listed by `q_l3f3_brand_not_found.sql`. |
| `label_unparsed`, reason `part_spans_decoration` | 1 | 5 | Apollo | No (listing), same reason. |
| `cut_refused` | 3 | 59 | BCRED 2 units (22: two bracketed cells "A (B - Class A Common Units)"), HPS 1 (37: "Cadence - Southwick, Inc.") | No (listing). The cut object (separator, occurrence, instrument words, tail pattern) cannot tell these cells from a company name or a bracketed instrument without naming it. The HPS refusal is a correct one (a company name). |
| `instrument_differs` | 6 | 17 | BCRED 4 units (12), HPS 2 (5) | No (listing). A difference in the instrument's name between page and label is a finding (N5), not a rule. |
| `head_over_cut` | 1 | 6 | Apollo | No (listing). The six over-cut issuers of `baseline_int_label_head_cut_over_cut`; no stated rule tells them from a brand followed by a distinct company name without reading the page. |
| `known_wrong_case` | 1 | 1 (case) | Apollo | No (listing). The rule case "Media Smile Brands Inc." recorded as known wrong. |
| `table_no_label_source` | 0 | 0 | | In principle (a `label_source` rule), but no bundle is built: measured 0, and `baseline_int_text_name_worklist_no_table_without_source` fails above 0. |

Total 22 units. The `label_unparsed` kind holds the 235 published unparsed labels (35 + 1 + 5 + 189 + 5, as the controller's recount). Not on the worklist: a label that
differs from the page in the ISSUER name (a finding, owner 2026-11-27). Ceilings for the listing kinds: `baseline_int_text_name_listings_within_ceiling`
(59, 17, 6, 1: measured, so a rise is something new to look at). The 8 proposable units give 8 bundles and 16 requests.

Unit grouping. A first plan was one unit per fund, reason and covering rule. Ares' 21 distinct `no_fit` cores are of three structures, so one pattern could not
describe them; a unit is therefore also split by a SHAPE FAMILY (macro `label_family`, the characters in var `name_family_separators`, `,;|&/`): every run of text
is W and a run of two or more further pieces is `,W+`. Ares has families `W` (15 cores), `W,W` (2) and `W,W+` (4). The families are a grouping, not a
reading (`q_l6_families.sql`). Not calibrated; a different set of separators is one line in `dbt_project.yml`.

Why the 179 Apollo head labels are listings and not proposals (a choice the owner should see, ruling 1 in the task report): their covering rule FITS them (that is why the head
cannot be cut), so a proposed second rule that fits too gives each of them two fitting rules, which `int_label_read` calls ambiguous and leaves unparsed. A
proposal could only help by replacing the Apollo rule, which reads thousands of other labels and is not an agent's to replace.

### 6.2 The bundle (`int_text_name_bundle`)

One JSON per proposable unit (2.6 to 4.8 thousand characters each; `q_l6_bundle_sizes.sql`; test `int_text_name_bundle_size`, ceiling 15,000 characters: the
caps allow about 12,000 and one request must stay small). It holds: up to 12 distinct label cores of the unit (a core is the label with its row number,
affiliation text and marker phrase cut out: the text a `label_split` pattern is matched to), for each the positions, dates, which decorations were cut, and
whether a principal, a share count and a spread were tagged (PRESENCE only, no value); the unit's shape family; the printed headings above the unit's positions
(level, text, positions: "the heading above"); the fund's own `label_split` rules in force during the unit's dates (rules, not values); and up to 6 cores
those rules read today (`must_not_fit`).

What is NOT in it, and a decision. The brief says the bundle shows "the printed cells of those rows". For a `label_split` unit I left the printed ISSUER and
INSTRUMENT cell OUT: the acceptance check compares the proposed label part with the page AFTER the proposal (check c), so page text in the bundle would let a
proposal copy the answer. The page is used only in the verdict (ruling 2). Nothing from production, no corrections, no numbers. Proof: the models read the
label models, `int_position_heading`, `int_context_feature` (presence flags) and the rule table only; pytest
`test_name_bundle_has_no_page_or_production_column` asserts that no ancestor of the bundle models holds a page-name model or production, and that no code line of
them names a printed cell column; `test_the_name_bundle_check_sees_a_page_dependency` is its false-positive guard. The units are read from
`int_text_name_unit_label`, not from the worklist, because the worklist reads the page for its other kinds.

### 6.3 The proposal contract (`name_proposal_contract.py`, `propose_rules.py --kind name`)

The model answers with `rule` or `cannot_tell`; never a row's answer. A rule is: `pattern` (RE2, matched in full to the core; named groups are the parts),
`parts` (from `issuer`, `instrument_text`, `rate_text`, `maturity_text`, in group order), `separators`, `match_cases` (cores with the exact text of every part) and
`no_match_cases`, plus `confidence` and `note`. The schema is `NAME_SCHEMA` in the contract module and is checked in code (`valid_name_reply`: every key,
types, the closed lists, and for `rule` a pattern, parts and both kinds of case); a reply that does not pass is kept as `.raw.txt` and counts as missing. Two requests per
unit with the answer options and the part names listed forward and reversed (pytest: the two prompts differ only in the order of the lists). The page is not
described beyond one sentence: the model is told the rule is also checked against the printed page, which it does not see.

### 6.4 Acceptance checks (`int_text_name_proposal_*`; a measurement, nothing is accepted by a model)

`proposals_to_seeds.py --kind name` turns the proposals of a run into seeds `text_name_proposed_rule` and `text_name_proposed_case` (header only until a run).
Before a rule is written to a seed it must compile in DuckDB (RE2) and the readings loader must accept it as a wrapper entry with its cases; a rule that does
not has `loader_ok` false, the message, and an EMPTY pattern (so no check ever runs it and a bad pattern cannot stop the build). Then, per unit and run:

| Check | Model | Rejects when |
|---|---|---|
| (a) its own cases behave | `int_text_name_proposal_case` | a match case does not fit or cuts differently, a no_match case fits, or a kind of case is missing |
| (b) every label of the unit rebuilds | `int_text_name_proposal_fit` | a core of the unit does not fit, or the text between parts holds more than white space and the declared separators (a part drops characters). The macro is the one of `int_label_part_rebuild` |
| (c) the page, each quarter apart | `int_text_name_proposal_page` | the proposed issuer differs from the printed issuer on any position of the unit (a core that does not fit counts as differs), or the proposed instrument differs from the printed one where both exist |
| (c') coverage | verdict | the page has an issuer for less than 0.8 of the unit's positions (var `name_verdict_min_page_share`, a judgement) |
| (e) the other labels of the fund | `int_text_name_proposal_break` | inside the rule's dates it also fits a label a fund rule already reads (ambiguous) or does not fit a label the default reads (it would become unparsed) |
| (d) both runs agree | verdict | the orders do not both answer `rule`, or the two patterns cut some core of the unit differently (the patterns themselves may differ) |

Verdict ladder (`int_text_name_proposal_verdict`): cannot_tell, unstable, loader_refused, rule_unusable, cases_fail, rebuild_fails, page_disagrees, page_covers_too_few,
would_break_other_labels, runs_differ, accepted_by_check. An accepted rule always shows `owner_acceptance = needed`: name patterns need the owner's acceptance once
per fund and format; the grade of a rule written to a wrapper is `untested`, and only `--owner-accepted` (unit keys) makes it `owner`. The accepted rule is dated
from the unit's first to its last report date (bounded on purpose: a later quarter needs a new unit and a new check; ruling 3). Unit tests
(`_text_name_proposed_tests.yml`): the ladder on ten made-up units (accepted; rebuilds but disagrees with the page; two runs that cut differently; unstable; would break
other labels; too little page; does not rebuild; a case fails; loader refused; cannot_tell), and each check on its own: the break counts (with four false positives), the
rebuild (a rule that drops a digit), the cases, the page by quarter (a footnote mark removed; a core that does not fit counts as differs; quarters apart).

### 6.5 Dry run on fixture proposals

Twelve hand-written files in `pytests/fixtures/name_proposals/fixture_name_run/` (each says FIXTURE; not model answers) on six real unit keys, put through the
real chain: `proposals_to_seeds.py --kind name` into the warehouse seeds (temporarily), `dbt build` of the check models, `evaluate_proposals.py --kind name`, then the seeds put
back to header only. Verdicts:

| Unit | Fixture | Verdict |
|---|---|---|
| Blue Owl 4d0ca742c2eebe2b (3 cores, 4 positions) | cut at the double space the label keeps where its affiliation text was cut out | accepted_by_check (agrees with the printed issuer on 4 of 4, 0 other labels broken) |
| HPS 00fecd97903c3835 | a pattern that drops the digit of "Preferred Stock 1 \|" | rebuild_fails |
| Blue Owl 4d4972ef999c0d7d | fits and rebuilds the unit's one label, cuts the issuer in the wrong place | page_disagrees (a rule that rebuilds but disagrees with the page is rejected) |
| Ares 743aae0e5c584c1a | forward a rule, reversed cannot_tell | unstable |
| BCRED 3bd17321202ef46c | cannot_tell in both orders | cannot_tell |
| Apollo e8d14d3747e63917 | a look-ahead (RE2 has none) | loader_refused |

Two lessons from the dry run, both real: a first, generic pattern for the Blue Owl unit (`.+?\s+First lien ...`) would have made 2,298 labels the fund already
reads ambiguous (check e), and a pattern for the HPS unit has to take the trailing digit into a part or the rebuild fails: the checks bite.
The accepted fixture rule was written to a SCRATCH copy of the five wrappers by `accepted_rules_to_wrappers.py --kind name --run-id fixture_name_run --wrappers-dir <scratch>`: the Blue Owl copy
gained one `label_split` entry (grade untested, dates 2026-06-30 to 2026-06-30, evidence starting with the agent mark); the other four copies and the real `warehouse/wrappers/` did
not change; the same call with `--check` exits 0. A rejected unit is not written (pytest `test_an_accepted_rule_is_written_to_a_copy_and_a_rejected_one_is_not`).
`label_split_rules_to_wrappers.py` keeps entries whose evidence starts with that mark (pytest `test_the_label_split_generator_keeps_an_agent_rule`).

### 6.6 The owner's list

For every `accepted_by_check` unit the owner sees, once per fund and format: fund, unit, pattern, parts, dates, the unit's positions and cores (`int_text_name_proposal_verdict`,
written to `<run>/verdicts.tsv` by `evaluate_proposals.py --kind name`). The rule stays `untested` until the owner says so (`--owner-accepted`). The list is empty today (seeds are header only).

### 6.7 What this cannot show

- A proposal that agrees with the page on every row of its unit shows consistency, not that the cut is right: page and label are typed by the same filer. A pattern can
  agree on the unit and be wrong on a later quarter's labels; the dates it carries stop at the unit's last quarter.
- 56 positions in 8 units are in scope for the agent. The 179 Apollo head labels, the 59 refused cuts and the 17 instrument differences are listed, not proposed: they need a change to a
  stated rule or are findings. Nothing in Part A shows that a proposal can help the Ares unit of 15 cores: several of its labels (for example "Limited partnership interests")
  carry no issuer at all, so no pattern on the label can agree with the printed issuer there; the verdict will then say page_disagrees, which is the right answer.
- The token and cost figures are estimates from character counts (3.2 characters a token), not measured.
- The 0.8 page share, the bundle caps (12 and 6) and the family separators are judgements, not calibrated.

### 6.8 The run (2026-11-28)

Run folder `warehouse/text_runs/2026-11-27_labels_run1/` (bundles, proposals, `usage.csv`, `verdicts.tsv`, `evaluation.txt`, `owner_acceptance.md`). Model `claude-sonnet-5-5`, 8 units, 16 requests (forward and reversed
option order), input 40,870 tokens, output 19,378 tokens, 0.28 USD, all stops `end_turn`, all 16 replies passed the schema. Seeds `text_name_proposed_rule` (16 rows) and `text_name_proposed_case` (69 rows).
Verdicts AS RUN (before fix round 1; section 6.9 gives the verdicts after it: no unit is accepted_by_check any more): accepted_by_check 2, page_disagrees 3, rebuild_fails 1, would_break_other_labels 1, cannot_tell 1. Ruling 24 (controller): the two accepted rules are NOT written to the wrappers; they wait for the owner
(`owner_acceptance.md`). Queries: `q_l6_run_rows.sql`, `q_l6_run_rows2.sql`, `q_l6_run_overlap.sql`.

| Unit | Fund, shape | Cores / positions | Verdict | Forward pattern | Why (numbers of `verdicts.tsv`) |
|---|---|---:|---|---|---|
| 4d0ca742c2eebe2b | Blue Owl, issuer and "First lien ..." split by a double space | 3 / 4 | accepted_by_check (as run; now would_break_other_labels, 6.9) | `(?P<issuer>.+?)\s{2,}(?P<instrument_text>(?:First\|Second) lien.*)` | passed: 4 of 4 issuers agree, 0 broken (it also fits the other unit's label, see 6.9) |
| 4d4972ef999c0d7d | Blue Owl, the same shape, one label | 1 / 1 | accepted_by_check (as run; now would_break_other_labels, 6.9) | `(?P<issuer>.+?)\s{2,}(?P<instrument_text>(?:First\|Second)\s+lien.*)` | passed: 1 of 1 agrees, 0 broken (it also fits the other unit's 4 labels, see 6.9) |
| 00fecd97903c3835 | HPS, `Issuer - Preferred Stock N \|` | 5 / 5 | page_disagrees | `^(?P<issuer>.+?) - (?P<instrument_text>(?:Preferred\|Common\|Class\|...)[^\|]*?)\s*\|$` | 8 differing rows (4 positions x 2 orders) at 2025-12-31: the label instrument ends in a number ("Preferred Stock 1"), the printed one does not |
| 3ea6f7e78c2303aa | Ares, a name then an instrument, no comma | 15 / 24 | rebuild_fails | `(?P<issuer>[^,\|]+?)\s*(?P<instrument_text>(?:First lien\|Second lien\|Senior subordinated\|Z\d+ preferred\|Membership interest).*)` | 3 of 15 cores do not fit in each order (cores_not_rebuilt 3 and 3) and 14 differing page rows over four quarters |
| 780757dd23c39f04 | Ares, comma lists with an instrument | 4 / 5 | page_disagrees | `^(?P<issuer>.+?)\s*,\s*(?P<instrument_text>(?:First\|Second) lien[^,]*?\|Catalog.*?)(?:\s*,\s*(?P<rate_text>\d.*))?$` | 4 differing rows (2 positions x 2 orders; quarters 2023-03-31, 2024-12-31) and 38,751 labels the fund already reads would become ambiguous |
| 743aae0e5c584c1a | Ares, two co-borrowers joined by "and", no instrument | 2 / 6 | would_break_other_labels (as run; now page_disagrees, 6.9) | `(?P<issuer>[^,]+(?:,\s*(?:Inc\|LLC\|L\.P\|Ltd)\.?)?,?\s+and\s+[^,]+?(...)?)` | agreed with the issuer on 6 of 6, but 2 labels the fund already reads also fit; the page prints an instrument the pattern does not yield (6.9) |
| e8d14d3747e63917 | Apollo, bare money-market fund names | 4 / 10 | page_disagrees | `(?P<issuer>US BANK GCTS\d+\|(?:State Street\|Goldman Sachs)\s.*)` | 2 differing rows (1 position x 2 orders, 2025-03-31) |
| 3bd17321202ef46c | BCRED, one label with an industry and an affiliation tail | 1 / 1 | cannot_tell | (none) | both orders said cannot_tell: no allowed part can hold the tail |

Did the two orders give the same rule? Of the 7 units with a rule in both orders, the two patterns cut every core of the unit identically in all 7 (`cores_cut_differently` = 0 for each), but the pattern TEXT was equal in 0 of 7
(they differ in spelling, for example `\s{2,}` and `[^|]+?`); the BCRED unit was cannot_tell in both orders. So 8 of 8 units were consistent between orders. The `runs_differ` rung of the ladder did not decide any unit.

Is each rejection right, or is the check too strict? Rows read in `q_l6_run_rows.sql` and `q_l6_run_rows2.sql`. No check was loosened.
- 00fecd97903c3835 (HPS): right. The page prints "Preferred Stock" where the label says "Preferred Stock 1" and "... 2" (two positions of one issuer). Both orders cut the number into the instrument, which differs from the page; no allowed part holds a bare number, so a pattern that drops it fails the rebuild instead. A real difference between label and page, not a bad pattern.
- 3ea6f7e78c2303aa (Ares): right, for two reasons. Two labels carry no issuer at all ("Limited partnership interests", "Series C-3 preferred shares"; the page prints "PumpTech, LLC and Impel CV-B, LP" and "Symplr Software Inc. and ..."), so no label pattern can agree with the page there. A third, "Zeppelin US Buyer Inc. and Providence Equity Partners IX-C L.P. Limited partnership interest" (2 positions), is a gap of the pattern's word list ("Limited partnership" is not in it). Also one label ends "Z2 preferred shares" where the page prints "Z1 preferred shares" (a label-against-page difference). So most of the rejection is real, one part is a fixable pattern.
- 780757dd23c39f04 (Ares): right on both counts. Dundee Eros (2024-12-31): the label says "Catalog of premier music intellectual property", the page "Limited partnership interest": a real disagreement. Pegasus (2023-03-31): the pattern's lazy instrument group stops at "First lien senior secured revolving" and leaves "loan" for the rate part, the page has "revolving loan": a pattern fault. The 38,751 broken labels are what check (e) is for (item below).
- 743aae0e5c584c1a (Ares): right and narrow. The pattern agrees with the page on all 6 positions but also fits 2 labels (2025-03 to 2025-09) that a fund rule already reads, which would then match two rules. Not too strict: a rule that makes an existing reading ambiguous must not be accepted.
- e8d14d3747e63917 (Apollo): right. The label "US BANK GCTS0095" against the page "US Bank GCTS0095" differs in case, a disagreement by the definition of the name read (a difference in case is not excused). Not a bad pattern: no pattern can make the label's text equal the page's.

Check (e) works as intended. A pattern that is generic enough to read the unit also fits labels the fund's existing rules read; at the dates of the rule each of those would match two rules and become unparsed. 780757dd23c39f04's pattern
(`.+?\s*,\s*(First|Second lien ...)`) fits almost every comma label of Ares in its dates: 38,751 labels broken. 743aae0e5c584c1a's is narrow and breaks 2. The count is the number of contexts, not of distinct labels.

New finding for the owner (not a failure of a check): the checks compare each proposal with the fund's existing rules and not with the other proposals of the same run. The two accepted rules fit each other's cores (3 of 3 and 1 of 1 each way, `q_l6_run_overlap.sql`), so writing both would make their 4 labels
ambiguous. `owner_acceptance.md` says to accept one rule only (4d0ca742c2eebe2b covers all 5 positions). `accepted_rules_to_wrappers.py` has no unit filter yet. Not changed here: a cross-proposal check or a filter is a change for the controller to decide.

What the run does NOT show.
- 16 requests on 8 units is no measure of the model's stability or of how often it finds a good rule. Eight units, one run per order, 2 acceptances: a sample for the pipeline, not an estimate of anything.
- The checks test rebuild and page agreement, not whether a name is right. An accepted rule shows consistency with the printed page on its own unit's rows, one quarter.
- The rejected units were not shown to need no rule; the 3 page_disagrees and the rebuild_fails mix real label-against-page differences with pattern faults, and the split above is by reading 30 rows, not a measure.
- Nothing was written to a wrapper. The page text of the units was not in the bundles the model saw.

### 6.9 Fix round 1 (2026-11-28)

Changes, then what they did to the real run. No new API call: the verdicts were recomputed from the saved proposals (`dbt build` of the proposal models, `evaluate_proposals.py --kind name`).

1. The accepted rules are frozen as data. Order of steps (also in the header of `accepted_rules_to_wrappers.py`): (1) verdicts exist; (2) the owner names the units and
   `--kind name --run-dir DIR --freeze [--units KEY,KEY] [--owner-accepted KEY]` writes `DIR/accepted_rules.json` (unit keys, fund, the whole wrapper entry with pattern, parts,
   separators, cases, dates, grade; not rewritten unless `--replace`); (3) `--check` and (4) the write read ONLY that record; (5) `load_readings.ps1` and a dbt build. Once a rule is
   written, its unit leaves the worklist and its proposal becomes `rule_unusable`; the record does not change, so `--check` after the rebuild reports no change, and a rule the record
   lists is never removed. A rule the record no longer lists is removed (retiring is a decision made in the record). `--run-id` is replaced by `--run-dir`.
2. `conflicts_with_accepted` (model `int_text_name_proposal_verdict`, on top of `int_text_name_proposal_ladder`, which holds the former ladder): two proposals of one fund that both pass the
   ladder, whose dates overlap and either pattern fits a core of the other's unit. Both get that verdict. The owner resolves it by `--units`, which writes only the named units; naming two units that
   conflict, a key that is not an accepted unit, or an `--owner-accepted` key that is not a chosen unit, is an error. Two accepted rules of one fund on disjoint labels are both written (pytest).
3. The page comparison counts a page instrument the pattern does not yield (no instrument part, or the core does not fit) as a page difference: on every row where the page has the part.
4. Every exported unit (the bundle manifest) gets rows; one with no valid reply in either order is `invalid_reply`.
5. A fixture run cannot be loaded as a real run: `proposals_to_seeds.py --kind name` refuses a folder named `fixture*` or with `FIXTURE:` notes without `--fixture`, refuses `--fixture` on a
   folder not named `fixture*`; `accepted_rules_to_wrappers.py` refuses a fixture run unless `--fixture` and a scratch `--wrappers-dir`.
6. The would-break check also counts labels that are unparsed for other reasons, outside the unit (any other unit's labels, unpublished labels), that the pattern newly fits (`unparsed_other_*`).

Verdicts of the real run, before and after (`verdicts.tsv` and `evaluation.txt` regenerated):

| Unit | Before | After | Cause of the change |
|---|---|---|---|
| 4d0ca742c2eebe2b (Blue Owl) | accepted_by_check | would_break_other_labels (2 labels, 1 in each order) | item 6: the pattern newly fits the other unit's label (VCI Asset Holdings LLC) |
| 4d4972ef999c0d7d (Blue Owl) | accepted_by_check | would_break_other_labels (8, 4 in each order) | item 6: the pattern newly fits the other unit's 4 labels |
| 743aae0e5c584c1a (Ares) | would_break_other_labels | page_disagrees (12 rows, three quarters) | item 3: the page prints "First lien senior secured loan" on all 6 positions and the label has no instrument, so no pattern on the label can yield it |
| 00fecd97903c3835 (HPS) | page_disagrees | page_disagrees | unchanged (8 rows) |
| 3ea6f7e78c2303aa (Ares) | rebuild_fails | rebuild_fails | unchanged verdict; page rows 14 to 22 (the instrument of the 3 labels that do not fit now counts) |
| 780757dd23c39f04 (Ares) | page_disagrees | page_disagrees | unchanged verdict; broken labels 38,751 to 38,793 (other unparsed labels newly fitted) |
| e8d14d3747e63917 (Apollo) | page_disagrees | page_disagrees | unchanged |
| 3bd17321202ef46c (BCRED) | cannot_tell | cannot_tell | unchanged |

(Superseded by 6.11: fix round 2 made the two Blue Owl units `conflicts_with_accepted`.) No unit is `accepted_by_check` any more. The conflict rung does not decide any unit of this run, in the state of fix round 1: the two Blue Owl units, which fit each other's labels, are stopped one rung earlier by the unparsed-labels count (both
fit labels the other leaves unparsed), the same fact seen from the other side. The rung is tested on made-up units (`int_text_name_proposal_verdict_conflicts`, with four false positives). Is the strictness right? The
unparsed-labels count is conservative by design (a rule that reaches labels nobody looked at is not accepted by a check); here it is also exactly the overlap of two rules for one format.

### 6.10 For the owner

- Controller ruling 25 (owner sheet `warehouse/text_runs/2026-11-27_labels_run1/owner_acceptance.md`): the recommendation is to accept NEITHER of the two Blue Owl rules that passed in the first reading. Reason in plain words: the only cue
  in those labels between the issuer and the instrument is a double space that our own affiliation cut leaves behind; the filing does not print it as a separator. (Wording amended by ruling 35 in the final fix wave: the space is NOT
  collapsed; the core keeps it by design, because the core maps back to label positions. The rule is still not to be accepted, because the
  space is ours, not the filing's.) The second unit is one label, which is no evidence of a format. And the two rules fit each other's labels. Cost of not accepting: 5 positions stay
  unparsed on the label side; the published page-led issuer and instrument are not affected.
- The 179 Apollo labels (the fund with head rules: `head_not_cut` 80, `head_brand_not_found` 94, `part_spans_decoration` 5) get no proposal by design (6.1). Reading them is a change to that fund's own rule, not agent work.

## 7. Task L7: constraints and findings for names (`int_text_name_word`, `int_text_name_constraint`, held and findings extended)

Run 2026-11-28 on the five funds, all quarters; fix round 1 the same day. Fund keys: 2554 Blue Owl, 3498 BCRED, 7532 Apollo, 7750 Ares, 8126 HPS.
Agreement between sources and a word list are consistency and a proxy, not correctness. No page was read by a person.

### What was built
- Seed `name_word` (41 words, one list for every fund, each with a reason): `debt`, `equity`, `affiliation`. Whole word, case ignored; a plural is its own
  row. It is NOT the page cut's `instrument_words` (a rule parameter that says which text after a separator is an instrument, so where to cut a cell);
  these words say what kind of claim an instrument text names. Test `name_word_plain` (plain letters, one list per word, a reason for each).
- `int_text_name_word`: per published issuer and instrument text, which list words it holds, a letter, a bracketed number inside the text.
- `int_text_name_constraint` (one row per accession, context_id, constraint; 750,707 rows): N1 to N10, result pass / fail / not_applicable, reason, tested
  value, rules involved. N1 runs on every label (177,182), the rest on the 63,725 published positions. N1 and N3 are the macros `label_part_rebuild_all`
  and `page_name_carry_problems`, the queries of the tests `int_label_part_rebuild` and `int_page_name_carry_source`, now shared (not re-implemented).
  N4 and N5 are read from `int_text_name_read`. N8 is the N4 comparison on carried positions: a failure is an N4 held row and is listed there, not twice.
- `int_text_name_held` gains the failures of N1, N2, N3, N6, N7, N9, N10; `int_text_name_finding` groups them (columns added: reasons, n_fair_value_not_positive, note).
- Finding id unchanged for N4 and N5: md5(cik | constraint | page rule key | label rule key). Key of a constraint with no rule of its own (N6, N7, N10): the
  rule that gave the tested text, in the slot of its origin (page rule key where the page gave it, label rule key where the label did), `none` in the other.
  N9: the label rule that covers the label (page slot `none`). N1: the label rule that read it. N2 and N3: the page rule (label slot `none`).
- Tests: `int_text_name_constraint_complete` (0), `baseline_int_text_name_constraint_n1`, `_n2`, `_n3` (severity warn above var `name_hard_max` = 0; they never
  fail the build and block nothing in this slice: the owner decides, controller ruling 28), `baseline_int_text_name_flags_within_ceiling` (var `name_flag_max`, per fund
  and constraint, errors above the measured count), held and finding completeness extended, 3 unit tests (word lists with false positives, the constraint logic,
  finding keys without a rule). The N1 to N3 tests are `baseline_*` because the invented CI fixture has a position with no issuer (N2 fails there, not in the five funds).

### Table 1: constraint by fund (published positions; N1 over all labels). Evaluated = pass + fail. Query `q_l7_constraint_by_fund.sql`; N3 per `q_l7f_n3_counts.sql`
Fund order in a cell: Blue Owl / BCRED / Apollo / Ares / HPS.
| Constraint | Evaluated | Pass | Fail | Not applicable |
|---|---|---|---|---|
| N1 | 23,985 / 58,501 / 19,323 / 55,038 / 20,335 | same | 0 each | 0 |
| N2 | 10,527 / 15,531 / 8,034 / 21,191 / 8,442 | same | 0 each | 0 |
| N3 | 10,527 / 15,531 / 8,034 / 21,190 / 8,442 | same | 0 each | 0 / 0 / 0 / 1 / 0 |
| N4 | 10,527 / 15,531 / 8,022 / 21,188 / 8,442 | 10,448 / 15,407 / 7,587 / 20,515 / 8,383 | 79 / 124 / 435 / 673 / 59 | 0 / 0 / 12 / 3 / 0 |
| N5 | 10,478 / 1,770 / 7,835 / 21,147 / 298 | 10,466 / 1,758 / 6,523 / 20,819 / 293 | 12 / 12 / 1,312 / 328 / 5 | 49 / 13,761 / 199 / 44 / 8,144 |
| N6 | 9,575 / 226 / 7,781 / 15,030 / 4 | 7,335 / 208 / 7,781 / 14,989 / 4 | 2,240 / 18 / 0 / 41 / 0 | 952 / 15,305 / 253 / 6,161 / 8,438 |
| N7 | 702 / 792 / 233 / 6,104 / 199 | 681 / 775 / 233 / 6,035 / 193 | 21 / 17 / 0 / 69 / 6 | 9,825 / 14,739 / 7,801 / 15,087 / 8,243 |
| N8 | 0 / 0 / 3,327 / 12,463 / 0 | 0 / 0 / 3,163 / 12,095 / 0 | 0 / 0 / 164 / 368 / 0 | the positions where nothing is carried |
| N9 | 0 / 0 / 8,009 / 0 / 0 | 0 / 0 / 7,829 / 0 / 0 | 0 / 0 / 180 / 0 / 0 | all other positions (Apollo 25) |
| N10 | 10,527 / 15,531 / 8,034 / 21,191 / 8,442 | same | 0 each | 0 |

Notes to the table.
- **N1 is true by construction** except for its gap check: the gaps are read from the label itself, so the parts rebuild the label whenever they do not overlap; only a part that
  drops characters can fail it. "0" is the expected result, not evidence of correct parts (a part cut in the wrong place passes).
- **N3 checks origins only.** The issuer (own row, or a row with facts above it in the same schedule) and, since fix round 1, the instrument (read from a column or cut from the issuer
  cell: its text must be found in a cell of the position's own printed row; 10,527 + 1,801 + 8,014 + 21,182 + 307 instruments, 0 not found, `q_l7f_instrument_own_row.sql`). It does not check that
  the text is right. The page models read the instrument from the position's own row by construction, so 0 is again the expected result.
- **N6 and N7 coverage (controller ruling 27).** They read the instrument TEXT only. A fund with no instrument column prints the kind as a section heading, so almost no row is evaluated:
  N6 evaluates 226 of 15,531 (BCRED) and 4 of 8,442 (HPS); N7 792 and 199. Blue Owl, Apollo and Ares have a column and are evaluated on 71 to 97 pct (N6) of their rows (Ares 71, Blue Owl 91, Apollo 97). **"N6 0" for HPS and
  "N6 18" for BCRED are not clean results**; they say almost nothing until slice C reads the kind from headings (class and lien). Not widened here.
- **A tagged or read zero counts as present.** A principal, rate or spread of 0 passes N6; a spread of 0 fails N7. Measured (`q_l7f_zero_facts.sql`): N6 passes decided only by zeros: 407 (all Ares), 0 in
  the other funds; N7 failures decided only by zeros: 0. Of Ares' 14,989 N6 passes, 407 rest on a zero fact.
- **N8 is the N4 comparison on carried positions** (exact text after the agree definition) and has no finding of its own: its failures are N4 held rows. The plan's independent form was
  "the carried issuer begins the label (letters and digits only)". Beside each other (`q_l7f_gap_causes_built_facts.sql`):
  | | carried positions | N8 here: label differs | plan form: carried issuer does not begin the label |
  |---|---|---|---|
  | Ares | 12,463 | 368 | 151 (12,312 begin it) |
  | Apollo | 3,327 | 164 | 3,327 (0 begin it: Apollo labels begin with the industry heading, the form cannot apply there) |
  The two forms differ because N8 here also counts case, punctuation and trailing-text differences and the plan form tolerates text after the issuer.

### Findings and held rows (queries `q_l7_findings.sql`, `q_l7_totals.sql`)
- Held rows 5,631 = 3,039 (N4 1,370, N5 1,669; unchanged from L5) + N6 2,299 + N7 113 + N9 180. N1, N2, N3, N10: 0.
- Findings 39 = 29 (N4, N5, unchanged ids) + 10 new: N6 Blue Owl 1, BCRED 2, Ares 1; N7 Blue Owl 2, BCRED 1, Ares 1, HPS 1; N9 Apollo 1. Sum of finding positions = held rows = 5,631
  (a failure is in exactly one finding of its constraint; a position can be in the finding of two constraints, for example N5 and N6 on one instrument text).
- **N6, rows whose fair value is not above zero: 2,275 of 2,299** (Blue Owl 2,240, Ares 35). That is **consistent with an unfunded commitment line; it is not proven.** A written-down loan has the same fair value,
  and the page models carry no fact that marks a commitment table (the table signature is a text, not a flag; no literal is added). Measured (`q_l7f_funded_sibling.sql`, same printed issuer, same filing,
  another context with a principal, rate or spread tagged or read): Blue Owl 2,180 of 2,240 have a funded sibling line and 60 have none; Ares 25 of 35 and 10 have none. The 70 with none are listed in
  `q_l7f_no_sibling_rows.sql` (first rows are undrawn revolving loans at a fair value of 0); they may be unfunded lines with no funded line, or written-down loans: not decided here.
  The other 24 N6 failures have a positive fair value: BCRED "Blocker Note" 14 and "Subordinated Notes" 4, Ares "Subordinated notes" 6.
- N7: preferred stock, shares or units that carry a spread (Series A preferred, perpetual preferred, preferred membership units; HPS Class D and Preferred Units). A preferred equity with a PIK
  spread is legitimate; slice C decides what a spread on equity means. Listed, not judged.
- N9: 180 Apollo = `head_not_cut` 80 + `head_brand_not_found` 94 + `over_cut` 6. The unparsed labels are the same labels as `baseline_int_label_unparsed` and the L6 worklist; N9 lists
  them once per position. The six over-cuts are those of `baseline_int_label_head_cut_over_cut`.
- N10: 0 in every fund, for the page and the label source (no letterless issuer, no bracketed number inside, no affiliation word).

### Gaps against the brief's first counts: the first definition, reproduced and decomposed (not tuned)
The first counts are defined in `q_l0_constraints.sql` (measurement 7 of `baseline_text_label_inputs_2026-11-26.md`). Run unchanged on today's tables (`q_l7f_old_definition.sql`) it **reproduces every first count
exactly** (N6 Ares 53, BCRED 15, Blue Owl 2,244, Apollo 0, HPS 160; N7 81, 61, 121, 8, 29; N8 Ares 12,312 of 12,463), so the gaps below are differences of definition, not of data.
The first definition: kind text = the printed instrument cell where the table has one, else the headings above plus the label text after " - "; word regexes including `term`, `revolv\w*`, `delayed draw`,
`interests?`, `common`; facts from `int_context_feature` flags; N7 counted a spread OR a principal; N8 was "the carried issuer begins the label" on text stripped to letters and digits.
Each change one at a time (`q_l7f_gap_causes.sql`, `q_l7f_gap_causes_built_facts.sql`):

| Count (Ares / BCRED / Blue Owl / Apollo / HPS) | First | 1. kind text = instrument text only | 2. seed words | 3. built facts (tagged + read) | Built |
|---|---|---|---|---|---|
| N6 | 53 / 15 / 2,244 / 0 / 160 | 53 / 0 / 2,244 / 0 / 0 | 53 / 0 / 2,244 / 0 / 0 | 41 / 0 / 2,240 / 0 / 0 | 41 / 18 / 2,240 / 0 / 0 |
| N7, spread only | 81 (with principal) / 61 / 121 / 8 / 29 -> 75 / 17 / 8 / 0 / 6 | 75 / 0 / 8 / 0 / 0 | 75 / 0 / 8 / 0 / 0 | 69 / 0 / 21 / 0 / 0 | 69 / 17 / 21 / 0 / 6 |

- **N6 HPS 160 -> 0 (and BCRED 15 -> 0): the kind text.** The first definition read the headings (and the label text after the dash) for the funds with no instrument column; the 160 and the 15 are debt words
  found in headings (shown by step 1: instrument text only gives 0 and 0). The built N6 reads the instrument text only (ruling 27); HPS evaluates 4 rows. BCRED's 18 are built-only: the page cut
  gives BCRED 1,801 instrument texts after the dash, 226 with debt words, 18 without facts ("Blocker Note", "Subordinated Notes"). The 160 reproduce on the first definition and move to 0 by this single change.
- **N6 Blue Owl 2,244 -> 2,240 and Ares 53 -> 41: facts.** Word lists change nothing (step 2). Replacing the `int_context_feature` flags by the tagged and read facts (step 3) removes 4 and 12 rows that have a rate or spread read from the page.
- **N7 Blue Owl 121 -> 8, Ares 81 -> 75, Apollo 8 -> 0, BCRED 61 -> 17, HPS 29 -> 6: a principal no longer counts.** The first N7 counted a spread OR a principal; a preferred equity has a principal. Spread only
  (rule of the plan text, "no spread"): 8 / 75 / 0 / 17 / 6 on the first definition. BCRED 17 and HPS 6 are headings-based and become 0 / 0 on instrument text only; the built 17 and 6 are page-cut instruments ("Class D Units"). Blue Owl 8 -> 21 and Ares 75 -> 69 are
  the facts again (step 3: 13 more Blue Owl preferred rows have a tagged or read spread; 6 Ares rows the flag counted as a spread have none): the built figure.
- **N8 Ares 151 of 12,463 -> 368: a different comparison**, see the note to the table (prefix form, kept beside the built one).
- **N9 616 of 8,034 -> 180 of 8,009:** the first N9 was "the label's text before the issuer is not exactly the two headings" over Apollo's 8,034 positions (`q_l7f_n9_old.sql`: 372 with the level 1 heading only,
  128 other, 102 issuer not in the label, 12 none, 2 level 0 only = 616); a position with no level 0 heading printed is not an error. The built N9 compares the label's heading parts with the printed headings and lists
  the unparsed head labels and the over-cuts (180).
- **N4 646 -> 1,370:** settled in L5 (the basis of the 646 was reproduced there).

### What this cannot show
- Words are a proxy: a debt word says the text names a loan, not that the position is one. A false match is listed for a person to judge.
- **Coverage of N6 and N7:** instrument text only. For the two funds that print the kind as a heading (BCRED, HPS) they evaluate 226 / 15,531 and 4 / 8,442 (N6), 792 and 199 (N7): "0" or a small count for them is not a clean result.
- N6 and N7 use tagged and read facts; a rate or spread that no model reads is absent, so a failure can be a read gap, not a filing fact. A zero counts as present (407 Ares N6 passes rest on a zero).
- **N1 is true by construction** except its gap check; **N3 tests origins only** (the issuer's row and schedule, the instrument's row), not whether the text is right.
- N10 is 0 partly by construction (trailing marks are removed before it runs); a bracketed number inside a real name is flagged, not changed.
- **N8 is the N4 comparison on carried positions** with no finding of its own; the plan's independent form (the carried issuer begins the label) is measured beside it above. A carried issuer that is wrong in the
  filing and typed the same on both sides passes both.
- "Fair value not above zero" is consistent with an unfunded commitment line and not proof of one (2,180 of Blue Owl's 2,240 have a funded sibling line; 60 do not).
- A pass is consistency, not correctness; no page was read by a person.

### For the owner: N1 to N3 (hard in the plan; severity warn in this slice, ceiling 0 each; they block nothing and the owner decides)
| Constraint | Failures now | Caveat | Recommendation for the next slice |
|---|---|---|---|
| N1 labels rebuild | 0 of 177,182 labels | true by construction except the gap check; a wrongly placed cut passes | Can block: it costs nothing today and stops a part that drops text. Its value is small, so blocking is a choice, not a safeguard of correctness. |
| N2 issuer present | 0 of 63,725 positions (5 have no page issuer and take the label's) | the CI fixture has one position without an issuer: its test is a baseline test, so a build that blocks on N2 needs that fixture position fixed first | Can block after the fixture is fixed. |
| N3 page part source | 0 of 63,725 (1 not applicable) | checks the origin only: the issuer's row and schedule and, since fix round 1, the instrument's row; not that the text is right | Can block with the ceiling kept at 0, on those terms. |

## 8. Task L8: name corrections as a test set, then applied (`int_correction_name`, `int_name_corrected`)

Run 2026-11-28 on the five funds. Fund keys: Ares 7750, BCRED 3498, Blue Owl 2554, Apollo 7532, HPS 8126.
**Agreement with the read is consistency, not correctness.** A typed correction and the page-led read can both be wrong; where they differ the page
decides only because the owner chose the page. No page was read by a person.

### What was built
- Seed `correction_field`: `issuer_name` and `instrument_description` (stores `row_corrections`, `row_corrections_by_context`, `agent_investigate_rules`) are
  no longer step `deferred`. They are step `text`, layer field `issuer` / `instrument_text`. (The step list of `_seeds.yml` is extended.)
- `int_correction_screen`: step `text` is not tested as a number; two corrections of one name with different text (white space made one space) conflict.
- `int_correction_name` (new, one row per correction target that passes the screen at step `text`): the correction against the READ value
  (`int_text_name_read`, page-led) with macro `name_difference` on both sides after `name_norm`. Outcomes: `no_op|reproduced_by_read` (agree: the read gives it;
  consistency, not a reason to retire the correction), `applied|` (differs, or the read has no value), `applied|instrument_withheld` (the read withholds this instrument by owner decision,
  `int_text_name_withheld`; the correction is applied with a distinct reason), withdrawals `no_op|already_absent` / `applied|`. Only `agree` counts as
  reproduced: case and punctuation differences are classified (`difference_kind`) and are NOT reproduced.
- `int_correction_application` takes the outcome of a step-`text` row from `int_correction_name` (after `target_not_position`); `value_before` is the read value,
  `value_after` the corrected text, `applied_at_step` `text`.
- `int_name_corrected` (new, downstream of the read): the corrected issuer and instrument text of each position after corrections, beside the read's value (the text
  analogue of `int_field_corrected`: never erase; a name is text, and `int_field_corrected` holds numbers in eleven fixed fields). 74,555 issuer rows (37 corrected) and
  42,710 instrument rows (41 corrected). `differs_from_page` is set on applied rows.
- Boundary: the read (`int_text_name_read` and everything it reads) still has no path to production or to `int_correction_application`. The two new models are
  downstream; pytest `test_text_models_no_production.py` now also forbids the read from depending on `int_correction_name` or `int_name_corrected` (and one test says the
  direction), with a false-positive guard.
- Tests: unit tests `int_correction_name_decisions` (12 cases incl. a case-only and a punctuation-only difference that are not reproduced, an instrument equal to the
  ISSUER the read gives, two targets of one label text decided each on its own context), `int_name_corrected_values`, screen cases for text (incl. a bridge naming several
  contexts and a key finding none, both refused), application cases for text; data tests `int_name_corrected_applies`, `baseline_int_correction_name_outcomes`
  (ceilings by field, store, fund, outcome|reason; a combination with no entry has ceiling 0; deferred has none, so a name correction deferred again fails) and the two new
  keys of `correction_outcome_max`.

### Key resolution of the label-text corrections (`q_l8_key_resolution.sql`, `q_l8_keys.sql`, `q_l8_keys_agent.sql`)
197 name corrections are keyed by label text, not by context (store `row_corrections`: 157 issuer, 40 instrument; the brief's 165 and 48 also count the 16
`agent_investigate_rules` rows, which are keyed by context: they add positions). Resolved by slice 5's route (`int_correction_target`, `identifier_native`: exact label text, within the
correction's filing, among the positions of the filing). Production applies a label-text correction to every row of the filing with that text and sets every match
(`pipeline/unified_holdings.py` lines 2399-2405 warn and apply to all matches; line 2452 `df.loc[mask, field] = value`), so several contexts would each be applied.
- Among positions: one context 196, several 0, none 1. The one with no native position is an HPS issuer correction located only through production's holdings (route
  `production_bridge`, slice 5 owner decision 2, a named debt); its context is one; the read reproduces it (no value change).
- Through `int_label.label_filed` over every role (exact text, within the filing): one context 152, several 44, none 1. The 44 "several" are a position plus other
  contexts of the filing that carry the same label text (not positions); they resolve to exactly one position each, so nothing is applied to a non-position. Trimmed
  text gives the same classes. No correction has more than one target row.

### Outcomes by store, fund and field (`q_l8_outcomes.sql`; ceilings in `name_correction_outcome_max`)
R = reproduced by the read (no_op), A = applied (reason empty), X = rejected `target_not_position`. None deferred (0); none failed.

| Field | Store | Ares | BCRED | Blue Owl | Apollo | HPS | Total |
|---|---|---|---|---|---|---|---|
| issuer | `row_corrections` (label text) | | A 5 | R 13 | R 135 | R 4 | R 152, A 5 |
| issuer | `row_corrections_by_context` | R 133, A 1 | R 29, A 20 | R 1 | R 52 | R 5, A 3 | R 220, A 24 |
| issuer | `agent_investigate_rules` (add_row) | A 8 | | | | | A 8 |
| issuer | all 409 | R 133, A 9 | R 29, A 25 | R 14 | R 187 | R 9, A 3 | **R 372, A 37** |
| instrument | `row_corrections` (label text) | R 7 | A 5 | R 26 | R 2 | | R 35, A 5 |
| instrument | `row_corrections_by_context` | R 44, A 6, X 2 | R 7, A 21 | R 34 | R 50, A 1 | R 7 | R 142, A 28, X 2 |
| instrument | `agent_investigate_rules` (add_row) | A 8 | | | | | A 8 |
| instrument | all 220 | R 51, A 14, X 2 | R 7, A 26 | R 60 | R 52, A 1 | R 7 | **R 177, A 41, X 2** |

Totals: 629 = **549 reproduced by the read (consistency: 49 with label agreement, 500 on untested page reads only)** + **78 applied** + **2 rejected**. The HPS issuer R 4 includes the one bridge correction.
- **Corrections on an instrument the read withholds (`int_text_name_withheld`, 70 rows): 0.** None is applied with the reason `instrument_withheld`; the pair has a ceiling of 0
  (`q_l8_summary.sql`, last rows). The 70 withheld instruments carry no correction today.
- **Rejected 2 (`target_not_position`, `q_l8_rejected.sql`):** two Ares instrument corrections ("First lien senior secured loan", filings 2025-03-31 and 2025-06-30) on the context
  of "Expereo USA, Inc. and Ristretto Bidco B.V.": a context of role `not_schedule` (rule 3: no fair-value fact), not a position after corrections. Not applied; the
  ceiling `rejected|target_not_position` moved 0 -> 2.
- The 16 `agent_investigate_rules` rows (8 issuer, 8 instrument) are positions an agent rule adds (promoted contexts) for which the read has no value: applied.

### The test set: reproduced by the read (`q_l8_summary.sql`, `q_l8_gap.sql`; older figure `q_l0_relabels.sql`)
- Issuer, context-keyed store: **220 of 244 reproduced** (brief: 212 of 244). Cause of the gap, exactly: +6 BCRED and +3 HPS where the page cell holds "Issuer - Class A Units"
  and the page cut (task L4) now reads the head as the issuer, which equals the correction (the older comparison was against the whole cell); -1 Ares where the correction differs from the
  page only in punctuation (`PCG-TAC-CV, LP` against `PCG-TAC-CV, LP.`), equal under the old letters-and-digits comparison and not equal under strict equality. 212 + 6 + 3 - 1 = 220.
- Instrument, context-keyed store: **142 of 149** where the read has an instrument; for the three funds with an instrument column **128 of 134** (brief: 132 of 134). The gap is 4 Ares
  corrections that are not equal under strict equality: 3 `label_longer` (the correction keeps a row number, "Senior subordinated loan 1", against the page's "Senior subordinated loan") and
  1 `punctuation_only` ("Series A-2preferred shares" against "Series A-2 preferred shares"). Blue Owl 34 of 34 and Apollo 50 of 50 as in the brief. BCRED adds 7 of 8 and HPS 7 of 7 (the
  cut instruments); 23 corrections have no read value (BCRED 20 whose cell has no separator, one Apollo row with no page row, 2 Ares not positions).
- **How strict equality changes the count:** corrections that differ only in punctuation or case, not reproduced and applied: issuer 1, instrument 1, case-only 0. Under the
  letters-and-digits comparison those 2 would be reproduced (551 instead of 549). All other applied corrections with a read value differ in more than that (issuer: 24 `page_longer`,
  4 `different`; instrument: 3 `different`, 3 `label_longer`, 1 `page_longer`).
- Label-text store: issuer 152 of 157 reproduced, instrument 35 of 40; the 10 not reproduced are BCRED (5 and 5).

### Corrections reproduced by the read (consistency): 549
(Final fix wave, F4: this heading said "retirable", which overstated it.) File `warehouse/docs/l8_reproduced_name_corrections.csv` (was
`l8_retirable_name_corrections.csv`; query `q_l8_reproduced_list.sql`, was `q_l8_retirable_list.sql`; `l8_export_list.py`): correction id, store, fund,
field, filing, context, key resolution, read source, read grade, read status, read value, corrected value. Reproduced means the page-led read gives
the corrected value today. What the read value rests on (`q_lf_f4_reproduced.sql`): **49 with label agreement** (grade checked: issuer 8, instrument 41)
and **500 on untested page reads only** (430 where the label differs: issuer 364, instrument 66; 70 page only, instrument). Every page rule is graded
untested. Production still applies these corrections. It is not a reason to delete a store row, least of all before another quarter shows the read
still gives the value. Nothing is deleted.

### Applied corrections whose value is not the read value: 78 (`q_l8_applied_list.sql`, file `warehouse/docs/l8_applied_name_corrections.csv`)
Each row: field, store, fund, correction id, filing, context, difference kind, read source, page status, label as filed, printed cell, read value, corrected value, the correction's reason.
- **Differs from a printed page value: 37** (issuer 29, instrument 8). `int_name_corrected.differs_from_page` is true on these.
  - BCRED 27: the printed cell has no separator (`Zoro Common Equity`, `Shelf Holdco Ltd Common Equity`, `RSC Topco, Inc.- Preferred Shares`, `Pigments LP Int`); the correction splits it into an issuer (`Zoro`) and an
    instrument (`Common Equity`). 24 issuer `page_longer`, 1 issuer `different` (Pigments Holdings LP against Pigments LP), 2 instrument (`LP Interest` against read `LP Interests`; `(BP Alpha Holdings, L.P.) - Class C Preferred Units`
    against read `Class C Preferred Units`). These look like splits the page cut cannot make (no separator), not a wrong page. A candidate for a rule, not decided here.
  - HPS 3: the printed cell says `NP Kaba Megersub, Inc.`; the correction writes `NP Kaba Mergersub, Inc.` (a typo in the filing corrected by an agent). The filed label of these three is another issuer.
  - Ares 7: instrument 6 (the 3 `label_longer` and the 1 `punctuation_only` above, and 2 `different`: `First lien senior secured Loans` against the page's `First lien senior secured loan`) and issuer 1
    (punctuation). These Ares corrections equal the label's text, not the page's; the page leads, so they publish the label's spelling over the page: the owner may wish to look at them.
- **Page silent: 41** (issuer 8, instrument 33): no page value at that position. Issuer 8: the Ares add_row positions. Instrument 33: BCRED 24 (printed cell with no separator, the read has no instrument; the
  correction supplies "Common Equity" and similar), Ares add_row 8, and 1 Apollo instrument on a context that is not a published position (no printed row, no read value).

### The 3 relabels the page does not reproduce (`q_l8_relabels.sql`, `q_l8_relabels_chars.sql`)
199 of 202 relabels (all Blue Owl, filing 0001812554-26-000027) equal the page: the corrected label starts with the printed issuer (letters and digits, case ignored); the filed label does on 1. The 3 that do not
differ from the printed cell by ONE accented letter (the corrected label is ASCII, the cell has the accent), so they equal the page once accents are removed:

| Correction | Filed label | Corrected label | Printed cell |
|---|---|---|---|
| 16bd9a13805e5605 (c-749) | `Maple Acquisition, LLC (dba Medicus) \| First lien senior secured delayed draw term loan` | `NELIPAK EUROPEAN HOLDINGS COOPERATIEF U.A. \| First lien senior secured EUR delayed draw term loan` | `NELIPAK EUROPEAN HOLDINGS CO` + U+00D6 + `PERATIEF U.A.` (instrument `First lien senior secured EUR delayed draw term loan`) |
| ffcbe38145928bb2 (c-887) | `Hercules Borrower, LLC (dba The Vincit Group) \| First lien senior secured revolving loan` | `H&F Opportunities LUX III S.A R.L (dba Checkmarx) \| First lien senior secured revolving loan` | `H&F Opportunities LUX III S.` + U+00C0 + ` R.L (dba Checkmarx)` |
| e2862cf3def22466 (c-929) | `Monotype Imaging Holdings Inc. \| First lien senior secured revolving loan` | `NELIPAK EUROPEAN HOLDINGS COOPERATIEF U.A. \| First lien senior secured EUR revolving loan` | `NELIPAK EUROPEAN HOLDINGS CO` + U+00D6 + `PERATIEF U.A.` |

The relabels act in `int_label` (the label check), not on the page-led value, so the published issuer for these three is the printed cell. Nothing is changed; the owner decides (owner question 9).

### Apollo's brand pairs and industry list as a test set, not rules (`q_l8_apollo_pairs.sql`, `_pair_misses.sql`, `q_l8_apollo_industry.sql`, `_industry_misses.sql`)
No model reads the pairs or the list to produce a value. Both are read from the wrapper copy by path in the diagnostic queries only.
- **Pairs: 733 pairs** (`dispatch.issuer_name_strip_re`, "Brand (?=Legal name$)"). 659 are found in the filed label of at least one published position (74 are in no published label); 6,922 pair/position
  matches on 6,919 positions. On those: heading level 0 equals the brand and the page issuer equals the legal name on **6,768** (97.8%); brand heading differs, issuer equal 113; brand equal, issuer differs 19; neither 22;
  with punctuation ignored 6,815 are equal on both. Pairs with at least one miss: 66 (file `warehouse/docs/l8_apollo_pair_misses.csv`); 630 pairs have at least one position where both are equal.
  The misses fall into patterns seen in the list: a trailing comma in the pair's brand ("Astound Broadband," against heading "Astound Broadband"), a spelling that differs from the heading ("Sketchers" and "Skechers", "R. R. Donnelley" and
  "R.R. Donnelley", "Special Retail" against "Carvana"), and a label that holds the pair while the position's heading and issuer are another company ("Alpha FMC" + "Actium Midco 3" on a position headed "Evelyn"): a reused member
  label. Not examined one by one; the file lists each pair with a miss, its counts and one example.
- **Industry list: 69 names** (50 in `dispatch.industry_from_identifier_re` and 19 in `staging.extra_industry_labels`). Of 8,024 published positions, 7,947 have a filed label that starts with a listed name; on **7,933** (99.8%)
  the printed heading level 1 equals that name; 14 do not (7 names; file `warehouse/docs/l8_apollo_industry_misses.csv`, e.g. a label that starts "Diversified Telecommunication Services" under the heading "Diversified Consumer Services"):
  the label's own industry text is another position's. 77 positions are not tested (no listed name starts the label). Equality ignores case and white space.

### Slice 5 ceilings that moved (`correction_outcome_max`, `dbt_project.yml`)
| Key | Old | New | Reason |
|---|---|---|---|
| `applied\|` | 1,711 | 1,789 | +78: 37 issuer and 41 instrument corrections not reproduced by the read |
| `deferred\|field_not_held` | 2,339 | 1,710 | -629: every issuer and instrument correction now has an outcome (the 1,710 left are classes, metadata and other fields) |
| `rejected\|target_not_position` | 0 | 2 | the two Ares instrument corrections on a `not_schedule` context |
| `no_op\|reproduced_by_read` | (new) | 549 | the corrections the read reproduces (consistency, see above) |
| `applied\|instrument_withheld` | (new) | 0 | no correction on a withheld instrument today |

549 + 78 + 2 = 629. No other ceiling in `dbt_project.yml` changed. New: `name_correction_outcome_max` (by field, store, fund, outcome|reason).
Two CI fixture expectations changed (`ci_fixture_expected_corrections`): the fixture's issuer corrections c-4 and c-91 were `deferred field_not_held`, now `applied` at step text.

### Build
Full build `PASS=1388 WARN=137 ERROR=0 TOTAL=1525` (start 1372 / 135 / 0 / 1507: +16 PASS, +2 WARN, +18 nodes). The 2 new WARN are the ceilings that now sit at a count (`no_op|reproduced_by_read` 549 and
`rejected|target_not_position` 2). pytest 372 passed (370 + 2). CI fixture PASS=103.

### What this cannot show
- Whether a correction typed by an agent was right. 549 corrections agree with the read: that is two sources agreeing, not a source check. The 78 that differ are applied because a correction is an explicit
  instruction for that position; the page decides where they differ only because the owner chose the page, and for 37 of them the published value is NOT the printed page value.
- That a correction reproduced today will be reproduced after a change to a page rule or to the filing: retiring waits for a later quarter.
- Production also re-derives the instrument type and the lien from a corrected instrument text (`_rederive_class_after_text_correction`, line 2467); classes are not held in this layer, so nothing is
  derived here from a corrected text.
- The Apollo pairs and industry list were tested only where a position has a printed row and a filed label; a pair that appears in no label (74) is untested.

## 9. Task L9: compare with production (`cmp_name`)
Agreement with production is consistency, not correctness. A name that both pipelines cut wrongly in the same way is `equal` here. A cause says which test the row meets; it does not say which
side is right (except where a pattern is named `old_wrong`, which follows the printed cell the owner chose to lead). No page was read by a person.

### What was built
- `cmp_name` (new, `models/intermediate/cmp_name.sql`, a `cmp_` model: it reads production and sits outside the text read). One row per (accession, context_id, field), field `issuer` or `instrument_text`, for each position
  that `cmp_row_set` has on both sides on the published basis, quarters in `cmp_excluded_quarter` left out. The warehouse value is `int_name_corrected.value` (after corrections); production's is `stg_holdings.issuer_name` /
  `instrument_description`, trimmed, empty is empty. Result `equal` (same characters), `differ`, `empty_here`, `empty_in_production`, `both_empty`.
- Every `differ` and every `empty_here` row has one cause from a closed list. Each cause is a stated test (the model header). The tests are applied in one order and the first that holds gives the cause. The column `tests_matched`
  names every test that holds, so an overlap is counted below. Nothing is assumed: a cause with no row shows 0.
- Macros (`macros/name_loose.sql`): `name_loose` (case, punctuation, white space ignored, "&" read as "and"), `name_collapse`, `name_decorated`. The loose form exists ONLY inside this comparison; it changes no stored value.
- Tests: `tests/cmp_name_key_and_cause.sql` (key, two fields per position, closed lists, cause among the tests that hold, `not_yet_explained` only where no test holds, `old_wrong` has its pattern, the value equals
  `int_name_corrected`'s, `equal` is the same text); 22 ceiling tests `baseline_cmp_name_*` (var `cmp_name_max`, totals per field and cause); two unit tests `cmp_name_issuer_causes` (25 positions) and
  `cmp_name_instrument_causes` (13 positions); pytests `test_cmp_name_is_outside_the_read`, `test_a_read_model_that_gained_cmp_name_is_caught` and `test_cmp_name_ceilings.py` (3).

### Causes, in the order they are applied
| # | Cause | Test (all on this row) | Fields |
|---|---|---|---|
| 1 | `convention` | equal in the loose form (and not already equal). Two companies that differ by one word are NOT convention (unit cases v3, v4) | both |
| 2 | `warehouse_from_correction` | the warehouse value comes from an applied correction (`status corrected`) and production's value is another | both |
| 3 | `production_corrected` | production's `corrected_fields` names this field (production applied a correction of its own) and the values differ | both |
| 4 | `malformed_label` | the label is `unparsed` and the warehouse value is the whole-label fallback (source label), or, for `empty_here`, the warehouse has no value to give | both |
| 5 | `production_keeps_row_number_or_marker` | production = the warehouse text followed only by the label's row number, footnote mark or affiliation text (removing them leaves no letter or digit) | both |
| 6 | `production_keeps_heading_text` | production = the label's industry and/or brand heading text followed by the warehouse text | both |
| 7 | `production_instrument_keeps_rate_text` | production's instrument = the warehouse instrument (or the label's instrument part) followed by the label's rate text and/or maturity text, loose form | instrument |
| 8 | `production_keeps_label` | production = the label's part of this field (loose form, optionally followed by the decorations) and the printed page gives a text that is not the label's (loose form) | both |
| 9 | `production_instrument_keeps_label_tail` | production's instrument = the warehouse instrument followed by text that is the END of the label (`int_label_read.core`), loose form | instrument |
| 10 | `old_wrong` | three patterns, listed below | both |
| 11 | `production_instrument_is_withheld_label` | `empty_here`: the warehouse holds no instrument and production's instrument = the label instrument held in `int_text_name_withheld` (decorations allowed) | instrument |
| 12 | `not_yet_explained` | none of the above | both |

`old_wrong` patterns (column `old_wrong_pattern`): `issuer_cut_inside_printed_name` (the page cell has a separator, the warehouse issuer is the printed text, production's issuer is a strict prefix of it and the next non-blank
character is a punctuation mark: production cut inside the printed name); `instrument_cut_early` (the same position's issuer has that shape and production's instrument is the cut-off rest of the issuer followed by the warehouse
instrument, decorations allowed; also when the warehouse instrument is empty); `instrument_begins_with_affiliation` (production's instrument = the label's affiliation text followed by the warehouse instrument, decorations allowed).
Every `old_wrong` row is in `warehouse/docs/l9_old_wrong.csv` (156 rows: label affiliation, row number, printed cell, both issuers). It is a pattern, not a verdict on the filing: the page leads because the owner chose it.

`production_corrected` was in the brief as "production's value equals the page reading and differs from the label". With the page leading, the warehouse value IS the page reading except where a correction changes it, so that
wording cannot hold for a row that differs. The test that can be stated is the one used: production's own `corrected_fields` names the field.

### Results (query `q_l9_results.sql`; 5 funds, published basis)
| Fund (CIK) | Field | Positions | equal | differ | empty_here | empty_in_production | both_empty |
|---|---|---|---|---|---|---|---|
| Ares (0001287750) | issuer | 19,779 | 19,424 | 355 | 0 | 0 | 0 |
| Ares | instrument | 19,779 | 12,783 | 6,996 | 0 | 0 | 0 |
| BCRED (0001803498) | issuer | 15,499 | 15,336 | 163 | 0 | 0 | 0 |
| BCRED | instrument | 15,499 | 1,741 | 40 | 24 | 22 | 13,672 |
| Blue Owl (0001812554) | issuer | 9,719 | 9,589 | 130 | 0 | 0 | 0 |
| Blue Owl | instrument | 9,719 | 8,720 | 999 | 0 | 0 | 0 |
| Apollo (0001837532) | issuer | 7,298 | 7,133 | 165 | 0 | 0 | 0 |
| Apollo | instrument | 7,298 | 234 | 6,997 | 49 | 0 | 18 |
| HPS (0001838126) | issuer | 8,442 | 8,272 | 170 | 0 | 0 | 0 |
| HPS | instrument | 8,442 | 261 | 46 | 46 | 0 | 8,089 |

Quarters that production has no rows for are not here (`cmp_excluded_quarter`). BCRED and HPS instruments are mostly `both_empty`: production fills 1,805 of 15,499 and 353 of 8,442 (section 5 of the inputs
record) and the warehouse reads an instrument only from the text after the separator in the cell (owner Q8). BCRED `empty_in_production` 22: the page cut reads an instrument after the separator and production leaves it empty.

### Causes per fund and field (query `q_l9_causes.sql`; totals `q_l9_totals.sql`)
Only causes with rows are shown; every other cause is 0 for that fund and field. The `old_wrong` instrument rows include the `empty_here` ones (BCRED 22, HPS 37).
| Fund | Field | Cause | Result | Rows |
|---|---|---|---|---|
| Ares | issuer | `convention` | differ | 213 |
| Ares | issuer | `production_keeps_label` | differ | 140 |
| Ares | issuer | `production_keeps_row_number_or_marker` | differ | 2 |
| Ares | instrument | `production_keeps_row_number_or_marker` | differ | 6,724 |
| Ares | instrument | `production_keeps_label` | differ | 249 |
| Ares | instrument | `convention` | differ | 19 |
| Ares | instrument | `production_instrument_keeps_label_tail` | differ | 3 |
| Ares | instrument | `not_yet_explained` | differ | 1 |
| BCRED | issuer | `convention` | differ | 89 |
| BCRED | issuer | `old_wrong` | differ | 39 |
| BCRED | issuer | `production_keeps_label` | differ | 34 |
| BCRED | issuer | `not_yet_explained` | differ | 1 |
| BCRED | instrument | `old_wrong` | differ 16, empty_here 22 | 38 |
| BCRED | instrument | `production_keeps_row_number_or_marker` | differ | 13 |
| BCRED | instrument | `production_keeps_label` | differ | 10 |
| BCRED | instrument | `production_instrument_is_withheld_label` | empty_here | 2 |
| BCRED | instrument | `production_instrument_keeps_label_tail` | differ | 1 |
| Blue Owl | issuer | `convention` | differ | 121 |
| Blue Owl | issuer | `production_keeps_label` | differ | 9 |
| Blue Owl | instrument | `production_keeps_row_number_or_marker` | differ | 986 |
| Blue Owl | instrument | `convention` | differ | 5 |
| Blue Owl | instrument | `old_wrong` | differ | 5 |
| Blue Owl | instrument | `production_corrected` | differ | 1 |
| Blue Owl | instrument | `production_instrument_keeps_label_tail` | differ | 1 |
| Blue Owl | instrument | `not_yet_explained` | differ | 1 |
| Apollo | issuer | `convention` | differ | 56 |
| Apollo | issuer | `malformed_label` | differ | 50 |
| Apollo | issuer | `production_keeps_heading_text` | differ | 47 |
| Apollo | issuer | `production_keeps_label` | differ | 10 |
| Apollo | issuer | `not_yet_explained` | differ | 2 |
| Apollo | instrument | `production_instrument_keeps_rate_text` | differ | 6,823 |
| Apollo | instrument | `production_instrument_keeps_label_tail` | differ | 147 |
| Apollo | instrument | `malformed_label` | empty_here | 49 |
| Apollo | instrument | `production_keeps_label` | differ | 17 |
| Apollo | instrument | `convention` | differ | 9 |
| Apollo | instrument | `not_yet_explained` | differ | 1 |
| HPS | issuer | `convention` | differ | 129 |
| HPS | issuer | `old_wrong` | differ | 37 |
| HPS | issuer | `production_keeps_label` | differ | 4 |
| HPS | instrument | `old_wrong` | empty_here | 37 |
| HPS | instrument | `production_keeps_row_number_or_marker` | differ | 44 |
| HPS | instrument | `production_instrument_is_withheld_label` | empty_here | 9 |
| HPS | instrument | `convention` | differ | 1 |
| HPS | instrument | `production_keeps_label` | differ | 1 |

Totals over the funds (the ceilings of `cmp_name_max`): issuer `convention` 608, `malformed_label` 50, `production_keeps_row_number_or_marker` 2, `production_keeps_heading_text` 47, `production_keeps_label` 197, `old_wrong` 76,
`not_yet_explained` 3. Instrument `convention` 34, `malformed_label` 49, `production_keeps_row_number_or_marker` 7,767, `production_instrument_keeps_rate_text` 6,823, `production_keeps_label` 277,
`production_instrument_keeps_label_tail` 152, `old_wrong` 80, `production_instrument_is_withheld_label` 11, `production_corrected` 1, `not_yet_explained` 3. `warehouse_from_correction` is 0 for both fields: the 78 published
positions whose value comes from an applied correction are all `equal` to production (26 + 14 BCRED / Ares instruments, 25 + 9 + 3 issuers, 1 Apollo instrument; query `q_l9_corrected_and_empty.sql`). The cause is defined and unit
tested, not assumed.

Overlap (query `q_l9_overlap_check.sql`; the first test in the order gave the cause): 6,759 Apollo instruments meet both `production_instrument_keeps_rate_text` and `production_instrument_keeps_label_tail` (the rate text is the end of
the label); 21 instruments meet `production_keeps_label` and the label tail; 2 BCRED issuers meet `production_keeps_label` and `old_wrong` (production's issuer is the label's, and also a strict prefix of the printed cell; the
cause stays `production_keeps_label`). No other pair.

### not_yet_explained: 6 rows, ceiling 3 (issuer) + 3 (instrument), file `warehouse/docs/l9_not_yet_explained.csv`
- Ares instrument 1: production "First lien senior secured revolving", the label is unparsed, the page prints "... revolving loan". Production dropped "loan"; no test covers it.
- BCRED issuer 1: "Penta CLO Beacon DAC -Units": the page prints the name and the instrument with no spaces around the dash; the cell has no separator by the page rule, so the `old_wrong` pattern (separator in the cell) does not hold.
- Blue Owl instrument 1: production "... delayed draw term loan, E, 0.055, 46472," (the start of the label's fact list, cut short); the label's end is longer, so the label-tail test does not hold.
- Apollo instrument 1: production "Convertible Bond" where the page prints "Corporate Bond" (and keeps the rate text); a different word, not a decoration.
- Apollo issuer 2: production "CoreTruCoretrust Purchasing Group LLC": the filed label doubles a brand fragment into the name and the label is unparsed; the printed cell says "Coretrust Purchasing Group LLC".
The ceiling is 3 + 3 because each is the measured count; any new row fails the build and needs a stated test or a listed reason. No test was tuned to a figure: the tests were written from a read of sample rows (row number glued
to the text, footnote mark, label tail, affiliation phrase, label with decorations). The first pass of the tests left 560 `differ` rows and 110 `empty_here` rows unexplained; the tests above were added for the
patterns seen in those rows, and each has a false-positive unit case.

### Five examples per cause (query `q_l9_examples.sql`)
| Cause | Field | Fund | Warehouse | Production | Label part |
|---|---|---|---|---|---|
| `convention` | issuer | Blue Owl | ConAir Holdings LLC | Conair Holdings LLC | ConAir Holdings LLC |
| `convention` | instrument | Blue Owl | Common equity | Common Equity | Common Equity |
| `convention` | issuer | BCRED | CFCo, LLC (Benefytt Technologies, Inc.) | CFCo LLC (Benefytt Technologies, Inc.) | CFCo LLC (Benefytt Technologies, Inc.) |
| `convention` | issuer | BCRED | Barings CLO Ltd 2019-IV | Barings Clo Ltd 2019-IV | Barings CLO Ltd 2019-IV |
| `convention` | issuer | HPS | The One Group Hospitality, Inc. | The ONE Group Hospitality, Inc. | The ONE Group Hospitality, Inc. |
| `production_keeps_row_number_or_marker` | instrument | Blue Owl | First lien senior secured loan | First lien senior secured loan 1 | First lien senior secured loan |
| `production_keeps_row_number_or_marker` | instrument | Ares | Senior subordinated loan | Senior subordinated loan 2 | Senior subordinated loan |
| `production_keeps_row_number_or_marker` | instrument | Blue Owl | First lien senior secured delayed draw term loan | First lien senior secured delayed draw term loan 1 | (same) |
| `production_keeps_row_number_or_marker` | instrument | Ares | First lien senior secured loan | First lien senior secured loan 2 | (same) |
| `production_keeps_row_number_or_marker` | issuer | Ares | WCI-BXC Purchaser, LLC and WCI-BXC Investment Holdings, L.P. | the same text followed by " (15)" | (same) |
| `production_keeps_heading_text` | issuer | Apollo | CI | SAVATREE CI | CI (heading "SAVATREE") |
| `production_keeps_heading_text` | issuer | Apollo | CI | Mariani CI | CI (heading "Mariani") |
| `production_keeps_label` | issuer | Ares | Cradle Lux Bidco S.A.R.L. and Hamilton Thorne Inc. | Cradle Lux Bidco S.A.R.L. | Cradle Lux Bidco S.A.R.L. |
| `production_keeps_label` | issuer | Ares | Storm Investment S.a.r.l. and Atletico Holdco, S.L. | Storm Investment S.a.r.l. | Storm Investment S.a.r.l. |
| `production_keeps_label` | instrument | Ares | Warrant to purchase Class A units | Warrant to purchase up to 7,422 078 Class A units | Warrant to purchase up to 7,422,078 Class A units |
| `production_keeps_label` | instrument | Ares | Class A units | Class A common units | Class A common units |
| `production_instrument_keeps_rate_text` | instrument | Apollo | First Lien Secured Debt - Revolver | First Lien Secured Debt - Revolver Interest Rate S+450, 1.00% Floor Maturity Date 4/1/2030 | First Lien Secured Debt - Revolver |
| `production_instrument_keeps_rate_text` | instrument | Apollo | First Lien Secured Debt - Delayed Draw | First Lien Secured Debt - Delayed Draw Interest Rate S+450, 1.00% Floor Maturity Date 10/2/2028 | (same) |
| `production_instrument_keeps_label_tail` | instrument | Apollo | First Lien Secured Debt | First Lien Secured Debt Interest Rate S+725, 0.75% Floor Maturity Date 3/17/2028 | (label unparsed) |
| `production_instrument_keeps_label_tail` | instrument | Ares | First lien senior secured loan | First lien senior secured loan, 0.0932, SOFR (M), 0.05, 45590, 48122, 125200000, ... | (label unparsed) |
| `production_corrected` | instrument | Blue Owl | First lien senior secured loan | First lien senior secured delayed draw term loan First lien senior secured loan | First lien senior secured delayed draw term loan |
| `malformed_label` | issuer | Apollo | (whole label) "Health Care Providers & Services Public Partnerships Investment PPL Equity LP Type Preferred Equity - Preferred Unit" | PPL Equity LP | (label unparsed) |
| `malformed_label` | instrument | Apollo | (empty) | First Lien Secured Debt - Term Loan Interest Rate S+385, 0.50% Floor Maturity Date 5/12/2028 | (label unparsed) |
| `production_instrument_is_withheld_label` | instrument | HPS | (empty) | Warrants 2 | Warrants |
| `production_instrument_is_withheld_label` | instrument | BCRED | (empty) | Class A Units | Class A Units |
| `old_wrong` (issuer cut inside the name) | issuer | HPS | Cadence - Southwick, Inc. | Cadence | Cadence - Southwick, Inc. |
| `old_wrong` (issuer cut inside the name) | issuer | BCRED | Box Co-Invest Blocker, LLC - (BP Alpha Holdings, LP) | Box Co-Invest Blocker, LLC | the same as the warehouse |
| `old_wrong` (instrument cut early) | instrument | BCRED | Class A Units | (BP Alpha Holdings, LP) - Class A Units | Class A Units |
| `old_wrong` (instrument cut early) | instrument | HPS | (empty) | Southwick, Inc. 1 | (none) |
| `old_wrong` (affiliation) | instrument | Blue Owl | First lien senior secured loan | Non-Affiliated Issuer First lien senior secured loan 1 | (label unparsed) |
`warehouse_from_correction` has no row to show. The `not_yet_explained` rows are all in the file above.

### Counts by pattern for old_wrong (query `q_l9_old_wrong_counts.sql`)
BCRED issuer `issuer_cut_inside_printed_name` 39 (22 where the page refused the cut with `tail_is_name`, 17 where the page cut at a later separator); BCRED instrument `instrument_cut_early` 16 differ + 22 empty_here; HPS issuer 37 (all
`no_instrument_word`, "Cadence - Southwick, Inc."); HPS instrument `instrument_cut_early` 37 empty_here; Blue Owl instrument `instrument_begins_with_affiliation` 5. Total 156 (76 issuer + 80 instrument).
The 22 BCRED rows whose printed cell reads like "GSO DL CoInvest CI LP (CustomInk, LLC - Series A Preferred Units)" are a judgement: the cell has an unclosed bracket, the warehouse keeps it as one name (the page rule refused the
cut), production cut at the dash and left "Series A Preferred Units)" as the instrument. The cut is `old_wrong` by the stated pattern; whether the right reading is one name or a cut before the bracket is an owner question for
the page rule, not decided here.

### Build
Start line `PASS=1388 WARN=137 ERROR=0 TOTAL=1525`. The full build with `cmp_name` read `PASS=1405 WARN=155 ERROR=1 TOTAL=1561`: the one error was a fault in my key test (a null cause compared with a pattern), fixed
afterwards; `dbt test --select cmp_name` then gave `PASS=17 WARN=18 ERROR=0 TOTAL=35`. So the full build is `PASS=1406 WARN=155 ERROR=0 TOTAL=1561` (derived, the fixed test was not re-run inside a second full build).
The +18 WARN are the ceiling tests that sit at a non-zero count. pytest 377 passed (372 + 5). CI fixture PASS=105 (103 + the 2 unit tests).

### What this cannot show
- That a cause names the reason production wrote what it wrote. The tests describe the text: production's value is the warehouse's value plus a row number, or the label's part, and so on. They do not read production's code.
- That a row counted `equal` or `convention` is correct: both sides could share one error.
- Cases where two causes hold: only the first in the order is given; `tests_matched` lists the others (overlaps above).
- Positions production has no rows for (the excluded quarters) and unpublished positions: not compared.
- `production_keeps_label` and `production_instrument_keeps_label_tail` read the label's parts, which a fund's rule cut; if the label rule cut wrongly, a production value equal to that cut still gets `production_keeps_label`.
- The `convention` test ignores every case, punctuation and white-space difference, including a hyphen or a missing separator that changes the meaning of a name. Digits are kept.

### Fix round 1 (2026-11-28, after review; owner ruling 30 by the controller)
Older paragraphs of this section that say `applied|` 1,789 or give no reason classes are superseded by this block.

**Reasons of an applied name correction (one each, first that holds; `int_correction_name`)**
1. `applied|instrument_withheld`: the read withholds this instrument (the label has one, the page rule has no instrument column, the cell gives none). **0.**
2. `applied|page_rule_gives_no_instrument`: an instrument correction where the fund's page rule has no instrument column and the cell gives no instrument (page value empty). **24** (BCRED: 4 label-text store, 20 by-context store).
   Wider than 1: it does not need a label instrument. 1 is a subset of 2, so 1 comes first.
3. `applied|label_text_over_page`: the correction agrees strictly (`name_difference` agree) with the LABEL's part for that field while the page prints another value (page has a value, the correction is not it). **0** under that definition
   (ceiling 0, `q_l8f_label_over_page.sql`, `q_l8f_typed.sql`). The page is silent -> never this class (unit case: a correction equal to a label-sourced read value is `reproduced_by_read`).
4. `applied|` (no reason): any other. 17 instrument (Ares 14: 8 agent add_row, 6 below; BCRED 2; Apollo 1) and 37 issuer.
Partition of the 41 applied instrument corrections: instrument_withheld 0 + page_rule_gives_no_instrument 24 + label_text_over_page 0 + no reason 17. Issuer 37: no reason. `int_name_corrected.reason` carries the class
(`correction_applied_<class>`) so a reader of the published value sees it. Reasons change no value: `cmp_name` reads values, not reasons (see below).

**Why `label_text_over_page` is 0, not the expected 7.** The 7 candidates are all Ares (6 instrument, 1 issuer; listing below). Six corrections end the filed label (the label's spelling over the page's), but none equals the label's PART:
the label split keeps the issuer's tail in the instrument part of a label with no comma before the instrument (part `Inc. Senior subordinated loan`, correction `Senior subordinated loan 1`); the 7th (`PCG-TAC-CV, LP` against printed
`PCG-TAC-CV, LP.`) differs from the page by a full stop and equals neither the label part nor the label. Not tuned to 7: the definition is the read's strict agreement with the label's part. A looser test (the correction ends the filed
label) would give 6 and a different rule; the owner can decide whether to add it.

**For the owner**
| Class | Rows | What they are | Recommendation |
|---|---|---|---|
| Label spelling over a different printed value (nearest class: the 7 below; `label_text_over_page` proper is 0) | 7 (Ares: instrument 6, issuer 1) | the correction publishes the label's spelling (a row number "1", "Loans", "A-2preferred") or a full stop over the printed value | Retire them: the page is right (they stay applied until the owner rules; changing which corrections apply is the owner's) |
| `page_rule_gives_no_instrument` | 24 (BCRED instrument) | the cell has no separator, so the page rule cannot read an instrument; the correction supplies a real one ("Common Equity", "LP Interest") | Keep: the instrument is real and no rule can read it |

Rows of the first class (`q_l8f_owner_rows.sql`): label as filed | printed cell | corrected value | recorded reason (the agent's own text, cut at 200 characters)
| Field | Label as filed | Printed cell | Corrected value | Correction's recorded reason |
|---|---|---|---|---|
| instrument | `Cardinal Parent, Inc. and Packers Software Intermediate Holdings, Inc. Series A-2preferred shares` | `Series A-2 preferred shares` | `Series A-2preferred shares` | the filer's member splits the company name at its first comma, so the instrument text starts with the rest of the name; set from the printed line |
| instrument | `Argenbright Holdings V, LLC, Amberstone Security Group Limited, Unifi Aviation North America LLC and Unifi Aviation Canada, Inc. Senior subordinated loan 1` (3 corrections: 1ca5da4e8aeadcc8, 8b1fe53552e6c382, c03bb687644ced1f) | `Senior subordinated loan` | `Senior subordinated loan 1` | same text as the first |
| instrument | `Cascade Parent Inc., Cascade Intermediate II, Inc., and Haveli Cascade Co-Invest I, L.P. First lien senior secured Loans` (2: 3c8c008fe7da195b, cd8bee72c9f7add7) | `First lien senior secured loan` | `First lien senior secured Loans` | same text as the first |
| issuer | `PCG-Ares Sidecar Investment, L.P., Limited partnership interest` (3cdb94c8e1102bd2) | `PCG-TAC-CV, LP.` | `PCG-TAC-CV, LP` | the filer's member names another company than the printed schedule line; set to the printed company name |
The recorded reasons say "set from the printed line" while the published value is not the cell as read here: the recorded line and the cell the page models read differ; not examined.

**A typed correction is normalised before it is stored** (trailing footnote marks removed, white space collapsed; macro `name_norm`, the way the read writes a name), in `int_correction_name` (`value_after`; header says so). Of the 629 name corrections
the stored value differs from the typed value on **0** (`q_l8f_typed.sql`). A correction whose value is only a mark has the outcome `rejected|value_is_only_a_mark` (never applied with an empty value): **0** (unit case n17). The screen's
conflict key collapses white space but does not strip marks, so `X` and `X (1)` on one position and field are a conflict and neither is decided (conservative; none in the data; screen unit case y9/y10).

**`cmp_name`:** it reads `int_name_corrected.value`, not the reason; no published value changed (applied 78 and the values are the same rows). After the build (`q_l8f_cmp_name.sql`): every `cmp_name` count equals its ceiling in `cmp_name_max` as set by L9 (issuer convention 608, malformed_label 50, old_wrong 76, production_keeps_label 197 and the rest; instrument convention 34, malformed_label 49, old_wrong 80, production_keeps_row_number_or_marker 7,767 and the rest); `warehouse_from_correction` is 0 for both fields, as its ceiling; nothing moved. (`empty_in_production` instrument has ceiling 22 and no row today; not touched by this round.)

**Build:** full build `Done. PASS=1408 WARN=156 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=1564` (derived start PASS=1406 WARN=155 ERROR=0 TOTAL=1561: +3 nodes, the three new ceiling tests; 2 at 0 pass, `page_rule_gives_no_instrument` at 24 warns). pytest 377 passed. CI fixture PASS=105.

**Ceilings (`correction_outcome_max`):** `applied|` 1,789 -> 1,765 (-24 moved to the reason), new `applied|page_rule_gives_no_instrument` 24, `applied|label_text_over_page` 0, `rejected|value_is_only_a_mark` 0 (and `applied|instrument_withheld` 0 as before).
`name_correction_outcome_max`: the two BCRED instrument entries split into `applied|` (1 and 1) and `page_rule_gives_no_instrument` (4 and 20).
`l8_export_list.py` refuses an output path outside `warehouse/docs` and imports `csv` at the top.

### Fix round 1 (2026-11-28; this replaces the cause list, cause table, ceilings and `old_wrong` list above where they differ)
Agreement with production is consistency, not correctness. A cause says which test a row meets, not which side is right.

#### What changed in the tests (order now: convention, warehouse_from_correction, production_corrected, row number or marker, heading, rate text, keeps_label, label tail, old_wrong, refused cut, withheld label, malformed_label, not_yet_explained)
1. `malformed_label` is last of the causes and needs a relation to production's value: the label is unparsed, the warehouse value is the whole-label fallback (or empty), and production's value (at least 4 letters or digits, loose form)
   is a contiguous part of the whole label (`int_label_read.core`). An unparsed label with an unrelated production value is `not_yet_explained`; `label_unparsed_reason` stays in the row. Unit cases m3 and y3.
2. `production_cuts_where_page_rule_refuses` (ruling 31): the two `old_wrong` cut patterns where `int_page_name_cell.cut_refusal` is not null. `old_wrong` keeps only rows where the page cut was made, and the affiliation pattern.
   Listed row by row in `warehouse/docs/l9_refused_cut.csv` (one row per position: cell text, refusal, held tail, production's issuer and instrument, warehouse instrument; query `q_l9_refusal_list.sql`).
3. `production_instrument_keeps_label_tail`: only for a label with no `rate_text` or `maturity_text` part; the remainder must reach the floor (var `cmp_name_min_chars` = 4) and the label core must END with the warehouse
   instrument followed by that remainder, not just any suffix. `production_keeps_label` needs a label part of at least the floor. Unit cases t3 ("Term Loan A" against "Term Loan") and k3 / kb.
4. `production_corrected` also needs production's value to differ from the read value. Unit case p3.
5. Ceilings are per fund, field and cause, zero included (`cmp_name_max` in `dbt_project.yml`, the fund key only there). `baseline_cmp_name_above` is an error above the number; `baseline_cmp_name_moved` is a warning on any
   difference, so a fall is seen too. The earlier comment that said a fall warns was wrong for the old tests (they warned on any count above 0 and never on a fall).
6. The row-number test no longer uses `replace()`: the rest of production's text, in the loose form, must be exactly the label's row number, marker or affiliation text, or two of them one after the other, each once. "11" against the
   row number "1" is not it (unit cases r6, rn2). The seed footnote-mark pattern is no longer used here: only the label's own marker counts (r3 and r5).
7. `label_part` takes one text per part by `arg_min(text, part_start)`; `tests/cmp_name_label_part_once.sql` fails if a part repeats (0 today). Warehouse values are `nullif(trim(...), '')` on both sides.

#### Basis (query `q_l9_basis.sql`): why 19,779 positions per field for Ares
Positions published in the warehouse (`int_row_corrected`, role position, `is_published`), those in `cmp_name` (published, on both sides, quarter not excluded) and the difference by reason.
| Fund | Published in the warehouse | In the comparison | Published on one side only | In an excluded quarter | Other |
|---|---|---|---|---|---|
| Ares | 21,201 | 19,779 | 0 | 1,422 | 0 |
| BCRED | 15,531 | 15,499 | 32 | 0 | 0 |
| Blue Owl | 10,527 | 9,719 | 1 | 807 | 0 |
| Apollo | 8,084 | 7,298 | 0 | 786 | 0 |
| HPS | 8,442 | 8,442 | 0 | 0 | 0 |
| Total | 63,785 | 60,737 | 33 | 3,015 | 0 |
An excluded quarter is one where production has no rows for the fund and date (`cmp_excluded_quarter`); it has no row in `cmp_row_set`. Production positions on one side only on the published basis: 0 (query `q_l9_basis_prod.sql`).
(The brief's 21,191 for Ares was not reproduced: 21,201 is measured.)

**Reconciled in the final fix wave (2026-11-28, ruling 34; `q_lf_basis.sql`).** The two figures are two bases, now one. 63,785 is the basis after
corrections (`int_row_corrected`), the one published basis for names since the wave; 63,725 is the positions with a printed published row
(`int_page_name_cell`), the basis the text read can see. The difference is exactly the 60 positions a correction made published that have no
printed row; no printed position is unpublished after corrections (0).

| Fund | After corrections | With a printed row | No printed row | How their names are given (`int_name_corrected`) |
|---|---|---|---|---|
| Ares | 21,201 | 21,191 | 10 | 8 issuer and instrument from a correction (added rows, no label read); 2 label read by the rule ("Cehntric", equal to production) |
| BCRED | 15,531 | 15,531 | 0 | |
| Blue Owl | 10,527 | 10,527 | 0 | |
| Apollo | 8,084 | 8,034 | 50 | the whole label as issuer (unparsed head_not_cut: no printed headings to cut at), 28 labels; instrument empty 49, from a correction 1 |
| HPS | 8,442 | 8,442 | 0 | |
| Total | 63,785 | 63,725 | 60 | |

All 60 are in the comparison (`cmp_row_set` both). The 50 Apollo ones are the 99 rows formerly called `malformed_label`, now
`warehouse_whole_label_no_page_row` (50 issuer, 49 instrument). So 21,191 was the page basis for Ares, not a wrong count.

#### Results per fund and field: unchanged (the equal / differ / empty_here / empty_in_production / both_empty table above)

#### Causes per fund and field after the fix round (query `q_l9_causes.sql`; the lines of the ceilings `q_l9_ceiling_yaml.sql`)
Causes not listed are 0 for that fund and field. I = issuer, N = instrument.
| Fund | Field | Cause | Result | Rows |
|---|---|---|---|---|
| Ares | I | `convention` | differ | 213 |
| Ares | I | `production_keeps_label` | differ | 140 |
| Ares | I | `not_yet_explained` | differ | 2 |
| Ares | N | `production_keeps_row_number_or_marker` | differ | 6,724 |
| Ares | N | `production_keeps_label` | differ | 249 |
| Ares | N | `convention` | differ | 19 |
| Ares | N | `production_instrument_keeps_label_tail` | differ | 3 |
| Ares | N | `not_yet_explained` | differ | 1 |
| BCRED | I | `convention` | differ | 89 |
| BCRED | I | `production_keeps_label` | differ | 34 |
| BCRED | I | `production_cuts_where_page_rule_refuses` | differ | 22 |
| BCRED | I | `old_wrong` | differ | 17 |
| BCRED | I | `not_yet_explained` | differ | 1 |
| BCRED | N | `production_cuts_where_page_rule_refuses` | empty_here | 22 |
| BCRED | N | `old_wrong` | differ | 16 |
| BCRED | N | `production_keeps_row_number_or_marker` | differ | 13 |
| BCRED | N | `production_keeps_label` | differ | 10 |
| BCRED | N | `production_instrument_is_withheld_label` | empty_here | 2 |
| BCRED | N | `production_instrument_keeps_label_tail` | differ | 1 |
| BCRED | N | `empty_in_production` (no cause) | empty_in_production | 22 |
| Blue Owl | I | `convention` | differ | 121 |
| Blue Owl | I | `production_keeps_label` | differ | 9 |
| Blue Owl | N | `production_keeps_row_number_or_marker` | differ | 986 |
| Blue Owl | N | `convention` | differ | 5 |
| Blue Owl | N | `old_wrong` | differ | 5 |
| Blue Owl | N | `production_corrected` | differ | 1 |
| Blue Owl | N | `production_instrument_keeps_label_tail` | differ | 1 |
| Blue Owl | N | `not_yet_explained` | differ | 1 |
| Apollo | I | `convention` | differ | 56 |
| Apollo | I | `malformed_label` | differ | 50 |
| Apollo | I | `production_keeps_heading_text` | differ | 47 |
| Apollo | I | `production_keeps_label` | differ | 10 |
| Apollo | I | `not_yet_explained` | differ | 2 |
| Apollo | N | `production_instrument_keeps_rate_text` | differ | 6,823 |
| Apollo | N | `production_instrument_keeps_label_tail` | differ | 147 |
| Apollo | N | `malformed_label` | empty_here | 49 |
| Apollo | N | `production_keeps_label` | differ | 17 |
| Apollo | N | `convention` | differ | 9 |
| Apollo | N | `not_yet_explained` | differ | 1 |
| HPS | I | `convention` | differ | 129 |
| HPS | I | `production_cuts_where_page_rule_refuses` | differ | 37 |
| HPS | I | `production_keeps_label` | differ | 4 |
| HPS | N | `production_cuts_where_page_rule_refuses` | empty_here | 37 |
| HPS | N | `production_keeps_row_number_or_marker` | differ | 44 |
| HPS | N | `production_instrument_is_withheld_label` | empty_here | 9 |
| HPS | N | `convention` | differ | 1 |
| HPS | N | `production_keeps_label` | differ | 1 |

`old_wrong`: 38 rows (BCRED 17 issuer + 16 instrument, Blue Owl 5 instrument), file `l9_old_wrong.csv` (was 156). Neutral cause `production_cuts_where_page_rule_refuses`: 118 rows = 59 positions (BCRED 22 positions: 22 issuer + 22 instrument rows;
HPS 37 positions: 37 + 37), file `l9_refused_cut.csv`. 156 = 38 + 118. The 59 are the 59 of ruling 31.
`not_yet_explained`: **8 rows** (issuer 5: Ares 2, BCRED 1, Apollo 2; instrument 3: Ares 1, Blue Owl 1, Apollo 1), every row in `l9_not_yet_explained.csv`; it was 6. The two new rows are the Ares issuers that keep a footnote
mark "(15)": the label's own marker field does not hold it, so they no longer pass as a marker (the test now strips only the label's own marker). No cause was widened to keep the count at 6. The ceilings are the measured counts.
Overlaps (query `q_l9_overlap_check.sql`; the first test in the order wins): 17 instrument rows meet `production_keeps_label` and the label tail; 2 BCRED issuers meet `production_keeps_label` and `old_wrong`. The 6,759 Apollo
rate-text / label-tail overlap is gone because the label-tail test now excludes labels that declare a rate or maturity part.

#### `empty_in_production`
22 rows, all BCRED instruments read by the page cut (source page, status read) where production has none; list `q_l9_empty_in_production_list.sql`. The ceiling is recorded per fund (BCRED 22, every other fund 0). My earlier
count was right: the one reported as "no row today" by the L8 fix round was not reproduced (cmp_name on the current tree: 22 for BCRED instrument; the test shows 22 on the L9 build too).

#### Examples, five per cause (query `q_l9_examples.sql`)
The rows of the earlier example table still stand for `convention`, `production_keeps_row_number_or_marker`, `production_keeps_heading_text`, `production_keeps_label`, `production_instrument_keeps_rate_text`,
`production_instrument_keeps_label_tail`, `production_corrected`, `production_instrument_is_withheld_label` and `malformed_label` (same rows). New or changed:
| Cause | Field | Fund | Warehouse | Production | Note |
|---|---|---|---|---|---|
| `old_wrong` | issuer | BCRED | Box Co-Invest Blocker, LLC - (BP Alpha Holdings, LP) | Box Co-Invest Blocker, LLC | the page cut at the last separator (no refusal) |
| `old_wrong` | instrument | BCRED | Class A Units | (BP Alpha Holdings, LP) - Class A Units | the same cell |
| `old_wrong` | instrument | Blue Owl | First lien senior secured loan | Non-Affiliated Issuer First lien senior secured loan 1 | affiliation text first |
| `old_wrong` | instrument | Blue Owl | First lien senior secured loan | Non-Affiliated Issuer First lien senior secured loan | |
| `old_wrong` | instrument | Blue Owl | First lien senior secured loan | Non-Affiliated Issuer First lien senior secured loan 2 | |
| `production_cuts_where_page_rule_refuses` | issuer | HPS | Cadence - Southwick, Inc. | Cadence | refusal `no_instrument_word` |
| `production_cuts_where_page_rule_refuses` | instrument | HPS | (empty) | Southwick, Inc. 1 | the held tail is the same text |
| `production_cuts_where_page_rule_refuses` | issuer | BCRED | GSO DL CoInvest CI LP (CustomInk, LLC - Series A Preferred Units) | GSO DL CoInvest CI LP (CustomInk, LLC | refusal `tail_is_name` |
| `not_yet_explained` | issuer | Ares | WCI-BXC Purchaser, LLC and WCI-BXC Investment Holdings, L.P. | the same text followed by " (15)" | the mark is not the label's marker |
(See the lists for every row; the refused-cut file has the HPS and BCRED rows.)

#### What this cannot show (added)
- The refused-cut rows are an owner question on the page rule: neither production nor the warehouse is shown wrong there.
- The floor (4) is a stated choice; a true explanation shorter than four letters or digits is `not_yet_explained`.
- A production value that is part of an unparsed label is `malformed_label` by containment: a short or common part could match by chance (the floor limits this; every such row is in the table above: Apollo 99).

## 10. Task L10: the CI fixture, the sweep of the slice's tests and the final counts (2026-11-28)

Run 2026-11-28 on the tree after task L9 fix round 1 plus the L10 changes (test files, fixture, records). L10 changes no model: the
full build has the same 1,545 nodes and the same line as before it. Queries: `warehouse/scripts/text/q_l10_final_counts.sql` and
`q_l10_corrections_cmp.sql` (run against `warehouse/target/warehouse.duckdb` after the full build). Fund keys are the CIKs: 1287750 Ares,
1803498 BCRED, 1812554 Blue Owl, 1837532 Apollo, 1838126 HPS.

**Agreement is not correctness.** Page and label are typed by the same filer. Agreement with production or with a correction is
consistency too. No page was read by a person. The residue run accepted no rule, so the agent method is unproven for names.

### 10.1 Results

| Check | Result |
|---|---|
| Full build (`.\warehouse\dbt.ps1 build --threads 2`, log `scratch/2026-11-28_l10/full_build.log`) | `PASS=1407 WARN=138 ERROR=0 SKIP=0 TOTAL=1545` |
| Python tests (`warehouse/pytests`) | 378 passed |
| CI fixture (`warehouse\ci\run_fixture_build.py`) | see 10.2 and `warehouse/ci/README.md` |

### 10.2 The CI fixture

Before L10 the fixture had one fund with no name rule: the name models ran on 25 labels with the global default, and one position had no
issuer (c-10, which broke N2). Now:

- Fund 1 (the old fund) has three `label_split` rules (pipe, comma, whole-or-dash with a `cut`), two `label_source` rules (its schedule with a
  `cut` and a carry; a second schedule with an instrument column) and eleven more positions, c-31 to c-42. Four printed issuer cells (c-7, c-8,
  c-24, c-25: they printed instrument words) are now empty, so the issuer is carried from the row above.
- Fund 3 (new, `0000000003`) has the head format (industry, brand, company, instrument), two heading rows printed above its three positions, a
  `label_split` rule with a `head_cut` and a `label_source` rule with an instrument column.
- Fund 2 is unchanged: no label rule and no page rule, so the global default reads its label and the page gives no issuer.
- New test `tests/ci_fixture_expected_names.sql` (enabled only by the fixture): 17 label outcomes, 31 label parts, 3 label decorations (a row number
  taken, one held, a relabel), 19 page cells, 25 reads, 4 held rows, 3 findings, 15 withheld instruments, the failures of the ten constraints, 5
  agreement rows, 4 corrected names, that every model of the chain has rows and that every rule kind (label_split pattern, cut and head_cut;
  label_source cut and instrument column) is in the fixture. Shown to bite: three changed expectations each returned one row.
- Corrections: c-4's issuer correction is now `no_op reproduced_by_read` (it was `applied`); three name corrections were added (c-32 issuer,
  c-36 and c-35 instrument): applied, the last two with the reasons `instrument_withheld` and `page_rule_gives_no_instrument`.
- Finding ids across two builds: step 8 of `warehouse/ci/run_fixture_build.py` builds `+int_text_name_finding` a second time from the fixture
  (parse, load, a new database) and compares the sorted ids. Three ids, identical. Not done for rates: the fixture has no rate text rule, so
  `int_text_rate_finding` has no rows, and no cheap rate rule exists.
- The fund-3 label that is unparsed on purpose needs a ceiling: the script passes `label_unparsed_max` as a command-line var, `{"0000000003": 1}`.
- Observation, no value is wrong: c-3's printed row has six cells in a table five cells wide, so it gets no column and no page issuer. The model
  names that case `no_issuer_cell`; the label gives the issuer. The expected-names test records it as it is.

### 10.3 The `baseline_*` tests that were renamed during the slice

| Test | Why it was renamed | Decision |
|---|---|---|
| `baseline_int_text_name_constraint_n1`, `_n2`, `_n3` (task L7) | The invented fund had one position with no issuer, so N2 failed in CI | Now plain tests (`int_text_name_constraint_n1`, `_n2`, `_n3`). The fixture's first fund reads that position from the page, so all three pass in CI (0 failures). They stay `severity warn` above ceiling 0 (controller rulings 4 and 28) |
| `baseline_int_page_name_rule_covers_signature` (task L4) | It lists a table signature with a published position and no `label_source` rule | Stays `baseline_`: the fixture has such a table on purpose (fund 2), to test "no page rule, the label is read" (`issuer_reason no_rule`, expected in `ci_fixture_expected_names.sql`). Giving fund 2 a rule would make the test run and lose that case |
| `baseline_int_text_name_worklist_no_table_without_source` (task L6) | Same: the worklist unit `table_no_label_source` is fund 2's table | Stays `baseline_`, the same reason |

The other `baseline_*` tests of the slice were never renamed; their ceilings are counts of the five funds (59 refused cuts, 235 unparsed
labels, 6 over-cut issuers, 7 held numbers, 56 no-fit labels, the flag and correction ceilings, the run-1 pair test, which reads one committed
run) and cannot hold on invented rows. `baseline_int_page_name_cell_mark_inside_text` (ceiling 0) could run in CI; it was left as it is.

### 10.4 Sweep of the slice's tests

- Every ceiling of the slice has a number and a reason in `dbt_project.yml` or in the test (read through the diff of `dbt_project.yml` from
  125a8615: each var has a comment above it).
- Two tests were `severity='warn'` with no number in the config: `int_page_name_carry_source` (N3) and `int_text_name_issuer_every_position`
  (N2). Both now warn above the var of their constraint (`name_hard_max`, 0). They never fail the build: controller ruling 28 (the owner decides
  whether N1 to N3 block).
- The generic `baseline_cmp_name_cause` (direction moved) warns on any difference from the recorded count, so the recorded count is its ceiling.
- WARN count: 130 before the slice (brief), 138 after. Added, 8: `baseline_int_label_row_number_page_held` (7: a trailing number the page prints as
  part of the name), `baseline_label_split_no_fit` (56: labels a rule covers by date and does not fit), `baseline_int_label_unparsed` (235: labels read
  as a whole issuer), `baseline_int_page_name_cell_cut_refused` (59: cuts of the issuer cell the guard refuses), `baseline_int_label_head_cut_over_cut`
  (6: issuers cut too much), `baseline_int_correction_no_op_reproduced_by_read` (549: corrections the read reproduces), `baseline_int_correction_rejected_target_not_position`
  (2: Ares instrument corrections on contexts that are not positions), `baseline_int_correction_applied_page_rule_gives_no_instrument` (24: BCRED
  instrument corrections). Removed: none of the 130. Added and removed inside the slice: `int_label_part_rebuild` (19 to 0),
  `baseline_int_label_part_held_number_outside_name` (7 to 0), and the 18 per-cause warnings of `cmp_name` (replaced by the moved test, silent at the recorded
  counts). The 8 are counted from the ledger and the build log (138 warning names listed); the list of the 130 at the base was not rebuilt.
- CI fixture warnings: 5 before and after (the generic unresolved-field baselines). Before L10 the fixture had 6: the sixth was
  `int_text_name_issuer_every_position` (N2), now clean.

### 10.5 Final counts on the five funds (all quarters, published positions; `q_l10_final_counts.sql`)

Published positions 63,725 (Ares 21,191; BCRED 15,531; Blue Owl 10,527; Apollo 8,034; HPS 8,442). Every one has an issuer (N2: 0 failures).
**Final fix wave note:** these are the positions with a printed row. The one published basis for names is now after corrections: 63,785 (Ares
21,201, Apollo 8,084, the others as here); the 60 without a printed row are reconciled in section 9 (end of "Basis") and counted in section 11.
Counts below that moved in the wave (held, N6, unparsed, the `cmp_name` cause name) are corrected in section 11.

| Model | Rows |
|---|---|
| `int_label` / `int_label_read` / `int_label_outcome` | 177,182 each (every labelled context) |
| `int_label_part` | 349,638 |
| `int_page_name_rule` / `int_page_name_cell` | 13 rules / 63,725 positions |
| `int_text_name_read` | 349,940 |
| `int_text_name_held` / `_withheld` / `_finding` | 5,631 / 11 / 39 |
| `int_text_name_constraint` | 750,707 |
| `int_text_name_worklist` | 22 units |
| `int_correction_name` / `int_name_corrected` | 629 / 117,265 |
| `cmp_name` | 121,474 (60,737 positions, two fields) |

Page against label, over all quarters (agree means equal after the footnote marks and white space are normalised; every difference is held):

| Fund | Part | Positions | Compared | Agree | Differ | Agree % | Page only | Label only |
|---|---|---|---|---|---|---|---|---|
| Ares | issuer | 21,191 | 21,188 | 20,515 | 673 | 96.82 | 0 | 3 |
| BCRED | issuer | 15,531 | 15,531 | 15,407 | 124 | 99.20 | 0 | 0 |
| Blue Owl | issuer | 10,527 | 10,527 | 10,448 | 79 | 99.25 | 0 | 0 |
| Apollo | issuer | 8,034 | 8,022 | 7,587 | 435 | 94.58 | 10 | 2 |
| HPS | issuer | 8,442 | 8,442 | 8,383 | 59 | 99.30 | 0 | 0 |
| Ares | instrument | 21,191 | 21,147 | 20,819 | 328 | 98.45 | 35 | 9 |
| BCRED | instrument | 1,801 | 1,770 | 1,758 | 12 | 99.32 | 31 | 0 |
| Blue Owl | instrument | 10,527 | 10,478 | 10,466 | 12 | 99.89 | 49 | 0 |
| Apollo | instrument | 8,014 | 7,835 | 6,523 | 1,312 | 83.25 | 179 | 0 |
| HPS | instrument | 307 | 298 | 293 | 5 | 98.32 | 9 | 0 |

Read beside the table (final fix wave, F6): (1) BCRED and HPS rows: the page and the label cut at " - " with the SAME instrument-word guard
(ruling 22), so where both cut, agreement checks one heuristic against itself and proves less than elsewhere. (2) Apollo issuer: the label's
head is cut at the headings printed above the position (ruling 3), so a `checked` Apollo issuer is not independent of the page. (3) Apollo
instrument 83.25%: 1,036 of the 1,312 differences are `punctuation_only`, 800 of them a label en dash against a page hyphen
(`q_lf_a2_instrument_diff.sql`); the read keeps both as printed and counts them as disagreements.

Latest quarter of each fund, issuer agree %: Ares 99.86 (2026-09-30), BCRED 99.76 (2026-06-30), Blue Owl 97.89 (2026-09-30), Apollo 97.07 (2026-09-30),
HPS 98.74 (2026-06-30). The BCRED and HPS instrument rows count only the positions where the page cell gives an instrument (1,801 of 15,531 and 307
of 8,442).

Value source of the published issuer and instrument (`int_text_name_read`, published, level null): issuer from the page 63,720 (checked 62,340, untested
1,380), from the label 5; instrument from the page 41,831 (checked 39,859, untested 1,972), from the label 9 (Ares, which has an instrument column).
Every page rule is graded `untested`, so `checked` means only that the label's part equals the printed text.

Held, withheld, findings: held rows 5,631 = N4 issuer 1,370 + N5 instrument 1,669 + N6 2,299 + N7 113 + N9 180 (the 532 N8 failures are listed under N4).
Findings 39: N4 19, N5 10, N6 4, N7 5, N9 1; by fund Ares 7, BCRED 11, Blue Owl 10, Apollo 7, HPS 4. Withheld label instruments 11 (BCRED 2, HPS 9: the label
has an instrument, the page rule has no instrument column and the cell gives none). Refused cuts, tail held beside the field: 59 positions (BCRED 22, HPS 37).

Labels no rule reads, published, 235: Ares 35 (no_fit), BCRED 1 (no_fit), Blue Owl 5 (no_fit), Apollo 189 (head_brand_not_found 94, head_not_cut 80,
no_fit 10, part_spans_decoration 5), HPS 5 (no_fit). Each is read as the whole label an issuer, grade untested. Published labels by outcome: split 41,548,
issuer_only 21,932, unparsed 235.

Constraints, rows evaluated: N1 177,182 pass; N2 63,725 pass; N3 63,724 pass and 1 not applicable; N4 fail 1,370; N5 fail 1,669; N6 fail 2,299; N7 fail 113;
N8 fail 532; N9 fail 180; N10 63,725 pass. N1 to N3 have 0 failures (they run as warnings; N1 is true by construction except for a part that drops text; N3
checks the issuer's origin and the instrument's presence in the printed row).

Name corrections, 629 (`q_l10_corrections_cmp.sql`): issuer 409 = no_op reproduced_by_read 372 + applied 37; instrument 220 = reproduced 177 + applied 41
(page_rule_gives_no_instrument 24, no reason 17) + rejected target_not_position 2. None deferred. Reproduced by the read (consistency): 49 with label
agreement, 500 on untested page reads only (`q_lf_f4_reproduced.sql`); production still applies them.

Comparison with production (`cmp_name`, 60,737 positions): issuer equal 59,754, with a cause 983 (convention 608, production_keeps_label 197,
production_cuts_where_page_rule_refuses 59, malformed_label 50, production_keeps_heading_text 47, old_wrong 17, not_yet_explained 5); instrument equal 23,739,
both empty 21,779, with a cause 15,197 (production_keeps_row_number_or_marker 7,767, production_instrument_keeps_rate_text 6,823, production_keeps_label 277,
production_instrument_keeps_label_tail 152, production_cuts_where_page_rule_refuses 59, malformed_label 49, convention 34, empty_in_production 22, old_wrong 21,
production_instrument_is_withheld_label 11, not_yet_explained 3, production_corrected 1). `old_wrong` 38 (BCRED 33, Blue Owl 5); `not_yet_explained` 8.

Residue run `2026-11-27_labels_run1` (task L6, run by the controller on 2026-11-28): 8 units, 16 requests (forward and reversed options), input 40,870 and
output 19,378 tokens, 0.28 USD. Verdicts: accepted_by_check 0; conflicts_with_accepted 2 (two Blue Owl units, 5 positions; each rule fits the other's labels);
page_disagrees 4 (26 positions); rebuild_fails 1 (24 positions); cannot_tell 1. Nothing was written to a wrapper.

### What this cannot show

- Whether any name is right. A fixture that passes shows the rules run as stated on invented rows. Agreement of page and label, and agreement with production, is
  consistency between two readings of text the same filer typed. No page was read by a person.
- That the residue method works: no proposed rule was accepted by its checks, so it has not yet produced a rule that a check accepted.
- Stability of finding ids across real quarters: the fixture shows the id does not depend on the build, for names only.
- The fixture's main schedule has no instrument column, as BCRED and HPS have none: the funds with a column are tested by the second schedule and fund 3.

## 11. The final fix wave (2026-11-28; the whole-branch review's fix list, controller rulings 34 and 35)

Requirements: `.superpowers/sdd/2026-11-26-text-slice-l-plan/final-review.md` section 4 (items 1 to 11). Report: `final-fix-report.md` beside it.
Queries: `warehouse/scripts/text/q_lf_*.sql` (`q_lf_b1_*`, `q_lf_b2_ordinal`, `q_lf_b3_double_space`, `q_lf_n6_zero`, `q_lf_label_refusals`,
`q_lf_tail_is_name_kind`, `q_lf_f4_reproduced`, `q_lf_a2_instrument_diff`, `q_lf_counts` are the reviewer's, copied; `q_lf_basis`, `q_lf_after`,
`q_lf_unparsed`, `q_lf_old_new`, `q_lf_n3_instrument` are new).

### 11.1 One published basis for names (F1, ruling 34)

What was built. The read (`int_text_name_read`) is unchanged: it cannot see corrections (pytest `test_text_models_no_production.py`). The
corrected basis is applied after it:
- `int_name_corrected` gains `has_page_row` (the position has a row of `int_page_name_cell`) and `label_unparsed_reason`, and status
  `no_page_row` (published after corrections, no printed row, no applied correction; reason `no_page_row_label_read`, `no_page_row_whole_label`
  or `no_page_row_no_value`). Each such position has a row for both fields, so an empty name is a row with a reason, never a missing row. A
  correction applied on such a position keeps status `corrected`. Decided by macros `name_corrected_status`, `name_corrected_read_reason`
  (`macros/name_corrected.sql`); unit test `int_name_corrected_values` (cases c11 to c15; false positives c14 unpublished, c15 with a printed row).
- `int_name_corrected_constraint` (per published position and check): `N2_issuer_present_corrected` (hard) and `whole_label_no_page_row` (flag).
  Unit test `int_name_corrected_constraint_cases` (N2 fails on q2 and q3; the flag fails on q4; false positive q5).
- `int_name_corrected_finding` (per finding id, the form of `int_text_name_finding`; the label rule key is now one macro, `name_label_rule_key`,
  used by both) and `int_name_corrected_listing` (per unit, the columns and key form of `int_text_name_worklist`; never proposable).
- Tests: `int_name_corrected_n2` (N2, warn, ceiling 0), `int_name_corrected_finding_complete` (every page position is published after corrections;
  two checks per position; ids recomputed; listing = flag failures), `int_name_corrected_no_page_row_fund_ceiling` (var `name_no_page_row_max`),
  `baseline_int_name_corrected_whole_label_no_page_row` (warn above 0, error above 50); `int_name_corrected_applies` extended (case 5).
- The unparsed ceilings count on the corrected basis, per fund AND reason (`label_unparsed_max` keyed cik then reason; suffix `_no_page_row`).
- `cmp_name`: `malformed_label` renamed `warehouse_whole_label_no_page_row`; it now tests exactly "no printed row and this layer's issuer is the
  whole label" (`int_name_corrected` reason on the position's issuer row), not production's value. Unit cases m1, mi1 (hold), m3, y2, mi2 (false
  positives: a whole label with a printed row; an empty value).

Counts (`q_lf_basis.sql`, `q_lf_after.sql`, `q_lf_unparsed.sql`):

| Count | Old | New | Why |
|---|---|---|---|
| Published positions, names | 63,725 (page basis) | 63,785 (after corrections) | one basis; the 60 are in the table of section 9 |
| N2 evaluated | 63,725 pass | 63,785 pass (0 fail) | on the corrected basis |
| Whole-label issuers with no printed row | not seen | 50 (1 finding, 1 listing unit, 28 labels) | Apollo, head_not_cut with no headings |
| Unparsed published labels (`baseline_max.int_label_unparsed`) | 235 | 285 | corrected basis |
| Apollo unparsed (`label_unparsed_max`) | 189 (one number) | head_not_cut 80, head_not_cut_no_page_row 50, head_brand_not_found 94, no_fit 10, part_spans_decoration 5 = 239 | by reason; +50 |
| Other funds' unparsed | Ares 35, BCRED 1, Blue Owl 5, HPS 5 | the same, key no_fit | by reason |
| `cmp_name_max` `malformed_label` (Apollo issuer / instrument) | 50 / 49 | `warehouse_whole_label_no_page_row` 50 / 49 | renamed, same rows |
| Positions with no printed row (`name_no_page_row_max`) | none | Ares 10, Apollo 50 | new ceiling |
| `int_name_corrected` rows | 117,265 | 117,314 (+49 explicit empty instrument rows) | explicit rows for both fields |

`int_name_corrected` by status after the wave: read 117,133; corrected 78 (54 `correction_applied` + 24 `..._page_rule_gives_no_instrument`), of which 17
on positions with no printed row (Ares 8 issuer + 8 instrument, Apollo 1 instrument); no_page_row 103 (label_read 4, whole_label 50, no_value 49).

### 11.2 One test per hard constraint (F2, ruling 35)

N1 `int_text_name_constraint_n1`, N2 `int_name_corrected_n2`, N3 `int_text_name_constraint_n3`; each warn, ceiling 0 (`name_hard_max`). Removed:
`int_label_part_rebuild` (severity error above `baseline_max.int_label_part_rebuild` 0: N1 did block until now; the key is removed too),
`int_text_name_issuer_every_position` and `int_text_name_constraint_n2` (page-basis N2), `int_page_name_carry_source` (N3). Kept to show each
check can fail: `int_label_part_rebuild_cases` (N1's gap check), unit tests `int_text_name_constraint_n6_n7_n10` and
`int_name_corrected_constraint_cases`, and the new `int_text_name_constraint_cases`. The CI fixture runs all three hard-constraint tests (they
read int_* models). Measured: N1 0 of 177,182; N2 0 of 63,785; N3 0 fail, 63,724 pass, 1 not applicable.

### 11.3 Label-side independence (F3)

`pytests/test_text_models_no_production.py::test_label_side_reads_the_page_only_where_a_ruling_allows`: each label model may read page data only
through its allow-list (`int_label`: `int_page_position`, `int_page_cell_column`, ruling 11; `int_label_read`: `int_position_heading`, ruling 3;
`int_label_outcome`: `int_page_position`; `int_label_part`: none), counting a parent that reaches the page through a model in between; no
`int_page_name_*` model may be an ancestor. `test_the_label_side_check_bites` runs it on a toy graph with both kinds of breach. Ruling 3 is an
exception to independence: an Apollo `checked` issuer rests on a cut point the page gave (noted beside the agreement table in 10.5).

### 11.4 N6 zero facts, N3 equality, records of N3 and the loader (items 5 to 7)

- N6 (ruling 29a; macro `name_n6_result`, cases `int_text_name_constraint_cases` a1 to a6): a row with debt words whose principal, rate and spread
  facts are all zero and whose fair value is not above zero FAILS, reason "debt words and only zero principal, rate or spread; fair value not above
  zero". Final review B4: all 407 such rows (Ares) have fair value at or below zero (`q_lf_n6_zero.sql`). Listed with the possibly unfunded rows:
  consistent with an unfunded commitment line, not proven. Ares N6 failures 41 -> 448 (`name_flag_max`); held rows 5,631 -> 6,038 (N6 2,299 ->
  2,706); findings unchanged at 39 (the 407 share the fund, constraint and rule of an existing N6 finding). A zero on a row with a positive fair
  value still passes (a5).
- N3 (ruling 29b; macro `name_instrument_in_row`): an instrument from its own column must EQUAL a cell of the position's own row, the cell taken as
  the page rule takes it (`name_norm`); a cut needs only to be contained, which is true by construction. `q_lf_n3_instrument.sql`: 39,723 column
  instruments all equal, 2,108 cut instruments all contained; 0 of 41,831 fail. Unit case q1 (a cell with a trailing mark) and cases b1 to b5.
- N3 test header now says 63,724 pass and 1 not applicable (it said 63,720 and 5). Loader notes 12 (head cut) and 13 (cut on `label_split`, known
  wrong head cases) added to `readings_loader/__init__.py` (no code change, version still 13). `int_correction_name` notes that `outcome_key` shows
  `applied|` for the 2 corrections the application rejects (`target_not_position`); not a value error.

### 11.5 The dash guard's two causes (item 8, ruling 23 D1)

`label_split_old_new_max`: `old_dash_cut_new_guard_refuses` (BCRED 284, HPS 95) split into `..._no_instrument_word` (BCRED 13, HPS 95) and
`..._tail_is_name` (BCRED 271), measured exactly (`q_lf_old_new.sql`). The second branch also requires the tail to match the rule's
`tail_is_name`, so a refusal of neither kind is `unexplained` (0). Of BCRED's 271, 229 contexts (52 labels) are real instruments that end in a
legal form ("... A2 Units Emerald JV LP"): a known wrong non-cut, **229 unpublished, 0 published** (`q_lf_tail_is_name_kind.sql`); the 22
published ones are closing-bracket cases. Known-wrong case added to `tests/int_label_split_cases.sql` (not to the wrapper rule's cases: that would
change the rule id and the residue run's unit keys).

### 11.6 Records (item 9) and mechanical items (item 10)

- "Retirable" dropped from this slice's records and models; list and query renamed (section 8). Reproduced by the read (consistency): 49 with
  label agreement, 500 on untested page reads only.
- 16(b) attribution corrected (section 4, L4 "Parked minor"); ruling 25's wording amended (section 6.10, the owner sheet).
- Shared-cut and en-dash notes beside the agreement table (10.5).
- 17(b) measured: 0 Ares labels in any quarter with an ordinal or lien code after a comma (`q_lf_b2_ordinal.sql`). The guard stays, as a limit.
- `macros/label_parts.sql`: the text before an affiliation segment that ends the label is now cut at the seed pattern's own lead
  (`aff_lead_start`), not at a pipe written in the macro. Same result on every label (the seed pattern starts with the pipe); `cmp_name` counts
  unchanged (`baseline_cmp_name_moved` passes).
- Literal "\n" removed from `tests/label_split_old_new_cut.sql`, `tests/label_split_cases.sql`, `pytests/test_text_models_no_production.py`; the
  lost newline in `tests/int_label_outcome_complete.sql` restored; the fund name removed from `scripts/text/q_l6_ladder_check.sql`; the
  old-against-new test header names both skipped funds with counts (51,411 of 51,411 and 7,929 of 7,929 contexts, by rule shape, not name).

### 11.7 What this cannot show

- That any name is right. The wave makes a fallback visible and counted; it does not make the 50 whole labels correct, and the 8 names that come
  only from a correction are checked against nothing in this layer.
- One test per constraint shows each check runs once; N1 is still true by construction except for the gap check.
- The label-side pytest reads the dependency graph from the SQL files; a page value passed through a seed or a source would not be seen.
- Agreement with the page, the label, production or a correction is consistency, not correctness. No page was read by a person.

## 12. Owner fixes 2026-11-28 (task L11, part A)

Four rule changes and one check, one commit each (`ab003665` A1, `ad42a1b8` A2, `e1c7a4a5` A3, `8d58335e` A4). Counts are from the build after each item and
the baseline copy of 2026-11-28 21:00 (`scratch/2026-11-29_l11/`, not tracked); the query files are `scripts/text/q_l11_*.sql`. Agreement of page and
label, and agreement with production, is consistency, not correctness. No page was read by a person.

### 12.1 A1. Bracket guard (dash cut; BCRED and HPS rules)

Rule, stated once in macro `label_dash_cut`, restated in `int_page_name_cell` and in the loader's `_source_cut`: a tail that `tail_is_name` refuses only
because the separator sat inside a bracket is cut when (1) the tail ends in `)`, (2) the tail without it holds no bracket, (3) the head holds more `(`
than `)`, (4) the tail without it holds an instrument word and does not end in a legal form. The bracket goes back to the issuer: `A (B - Class A Units)`
is issuer `A (B)`, instrument `Class A Units`. The issuer is then not a verbatim slice of the cell or label, so the row says so: `bracket_moved` on
`int_page_name_cell`, `int_text_name_read` and `int_name_corrected`; `moved_bracket` on `int_label_part` (the label part stays the verbatim slice `A (B`;
macro `name_label_parts` puts the bracket back for the comparison). The guard is narrower than "the only unmatched closing bracket is last": a tail with
any other bracket stays refused (cost: such a cell is held, not cut). N1 allows the moved bracket in the gaps and tail of that label only.
Cases (invented plus the two real cells): cut `Foo (Bar - Class A Units)` and the two GSO cells; refused (false positives) `Foo (Bar - Class A) Units`,
`Foo - Class A Units)`, `Foo (Bar - Common Cause Inc.)`, `Foo (Bar - Mezzanine Tranche)`, `Cadence - Southwick, Inc.`, and the known wrong non-cut
`AGI Group Holdings LP - A2 Units Emerald JV LP`.

| Count | Old | New | Query |
|---|---|---|---|
| Page cuts refused (published positions) | 59 | 37 | `q_l11_a1_refused.sql` |
| Page cuts made | 2,108 | 2,130 | `q_l11_c1_rows.sql` |
| Label contexts cut by the guard (all / published) | 0 | 42 / 22 | `q_l11_a1_label.sql`, `q_l11_a1_moved.sql` |
| `bracket_moved` rows: page cell / corrected issuer / corrected instrument | 0 | 22 / 22 / 22 | `q_l11_a1_moved.sql` |
| `int_label_part` instrument parts | 74,653 | 74,695 (+42) | `q_l11_c1_rows.sql` |
| `int_name_corrected` rows | 117,314 | 117,336 (+22 instruments) | same |
| BCRED instrument agree / compared | 1,758 / 1,770 | 1,780 / 1,792 | `q_l11_c2_agree.sql` |
| Residue worklist units | 22 | 20 (the two BCRED `cut_refused` units) | `q_l11_c1_rows.sql` |
| N1 failures | 0 | 0 | `q_l11_a1_moved.sql` |
| `baseline_max.int_page_name_cell_cut_refused` | 59 | 37 | `dbt_project.yml` |
| `label_split_old_new_max` BCRED `..._guard_refuses_tail_is_name` | 271 | 229 | `q_l11_oldnew_exact.sql` |
| `label_split_old_new_max` BCRED new reason `old_cut_unbalanced_bracket` | 0 | 42 | same |
| `cmp_name_max` BCRED issuer `convention` | 89 | 111 | `q_l11_cmp_diff.sql` |
| BCRED issuer `production_cuts_where_page_rule_refuses` | 22 | 0 | same |
| BCRED instrument `convention` | 0 | 22 | same |
| BCRED instrument `production_cuts_where_page_rule_refuses` | 22 | 0 | same |

Cause of the 22 against production: production's cut leaves the bracket on the instrument (`Class A Common Units)`) and takes it off the issuer; the pair is
equal in the loose form (punctuation ignored), so the existing cause `convention` holds; nothing is `not_yet_explained`. The 229 left in
`..._tail_is_name` are the real instruments ending in a legal form (all unpublished). The 42 label contexts: 22 published, 20 unpublished, as the brief
expected. Issuer agreement for BCRED did not move (page and label both had the whole cell before and both have the moved form now).

### 12.2 A2. Ares label issuer, trailing comma

Measured: 119 Ares label issuer parts (all published, all from the pipe rule, first quarter 2026-03-31) ended in a comma (the brief said 116: that was
the count of differences against the page). Cause: the pipe pattern `(?P<issuer>[^|]+?)\s*\|` takes the comma of the label text `Issuer, | Instrument`
into the issuer. Fix: the Ares pipe rule has its own pattern with an optional comma between the lazy issuer and the pipe, and declares `,` a separator
(the gap `, | ` holds declared separators only, so the part still maps to label positions). Blue Owl's pipe rule keeps the old pattern (no Blue Owl
issuer ended in a comma). Cases: `Petvisor Holdings, LLC, | ...`, `Foo , | ...`; false positives `Foo Inc. | ...` (the period stays), `Foo, Bar & Co. | ...`
(an inner comma stays). 2 of the 119 still differ from the page for another reason (not chased).

| Count | Old | New |
|---|---|---|
| Ares issuer: page against label differ / agree | 673 / 20,515 | 556 / 20,632 |
| Held rows (N4 Ares) | 673 | 556 |
| `int_text_name_held` total | 6,038 | 5,921 (after A2) |
| `label_split_old_new_max` Ares new reason `old_pipe_cut_keeps_comma` | 0 | 119 |

`cmp_name` did not move (production keeps the comma too: it falls under `convention` before and after). Not fixed, adjacent: 22 Apollo label issuers
(head part) also keep a trailing comma (`q_l11_a2_before.sql`, kind `marker_or_lien`); they are not in the owner's list.

### 12.3 A3. Asterisk mark

Seed `page_name_mark_pattern`, row `footnote_digit_mark_trailing` (rule data; the macro `name_mark_pattern` and the page cell read it, so one definition
for both sides): `(?:\s*(?:\(\s*\d{1,3}\s*\)|\*+))+\s*$`. An asterisk inside a name stays. Measured across the five funds (`q_l11_a3_before.sql`,
`q_l11_a3_after.sql`): 30 Blue Owl page issuers ended in `*` (page side); on the label side 4 Apollo issuer parts, all unpublished and label-only; no
instrument text, no other fund. After the change no published value ends in an asterisk and none has one inside. Unit cases: `Foo (fka Bar Inc.)*`,
`Foo (2)**`, a tail `Class A Units*`; false positives `A*B Holdings` (page) and `A*B Corp` against `AB Corp` (read: punctuation_only).

| Count | Old | New |
|---|---|---|
| Blue Owl issuer: page against label differ / agree | 79 / 10,448 | 49 / 10,478 |
| `int_text_name_finding` | 39 | 38 (one Blue Owl N4 finding of 11 positions gone) |
| `cmp_name` Blue Owl issuer `convention` / `equal` | 121 / 9,589 | 95 / 9,615 (26 of the 30; the other 4 are not in the comparison) |
| `cmp_name_max` Blue Owl issuer `convention` | 121 | 95 |

### 12.4 A4. Apollo label instrument, rate text

Shapes of the 175 label instrument parts that held rate text (`q_l11_a4_before2.sql`): rate text with no heading at all (about 100: `Term Loan S+600, 1.00% Floor`);
another spelling of the heading (`Rate`, `Interest Date`, `Interest type`); a bare percentage (`Corporate Bond 6.25%`); a date with no `Maturity Date`
(`... Floor 8/31/2028`); no space before the token (`Interest RateE+550`, `RevolverS+475`). Fixed, as one stated rule: the rate text starts at `Interest Rate`,
`Rate`, `Interest Date`, `Interest type` or directly at a rate token (letters, a plus sign, digits; or a percentage); the maturity text is `Maturity Date ...`
or a bare `m/d/yyyy` at the end. `Class A+ Units` and `Series 2 Units` stay in the instrument (false positives). Not fixed: 2 labels with no space before the
token (`First Lien Secured Debt - RevolverS+475,`); no rule on spaces can be stated without cutting names.

| Count | Old | New |
|---|---|---|
| Label `rate_text` parts / `maturity_text` parts | 7,448 / 7,586 | 7,618 / 7,612 |
| Apollo instrument: page against label differ / agree | 1,312 / 6,523 | 1,184 / 6,651 |
| `label_split_old_new_max` Apollo new reason `old_instrument_keeps_rate_text_no_heading` | 0 | 170 |
| `cmp_name_max` Apollo instrument `production_instrument_keeps_rate_text` | 6,823 | 6,837 |
| `cmp_name_max` Apollo instrument `production_keeps_label` | 17 | 3 |
| Published label instruments with rate text left | 175 | 2 (corrected in fix round 1, section 12.11: the rate text left, but 34 published label instruments kept the heading word "Interest", 24 of them differing from the page; after the fix 12 end in "Interest": 10 "Membership Interest", correct, and 2 artifacts) |

### 12.5 A5. The 19 BCRED issuers at 2022-09-30 (check only, nothing changed)

List and printed rows: `q_l11_a5_list.sql`, `q_l11_a5_rows.sql`. All 19 sit in the one filing 0001803498-22-000021. For each, all six tagged facts of the position's
context are placed in ONE printed row (`q_l11_a5_facts.sql`: one row per context), and the printed issuer cell of that row is the page issuer, as printed
with its footnote marks (for example row 547 `Radnet, Inc. (6)(10)`). So the page read attaches the position's own numbers to the printed row they are in: verdict
(b), the label is not the name printed on the row that carries that context's facts. Not (a): all 19 issuers are `own` cells (no carry), and the placement is by
the context's own facts.

| Printed row | Page issuer (printed) | Label issuer |
|---|---|---|
| 367 | COP Home Services TopCo IV, Inc. | Pike Electric Corp. |
| 545 | PPV Intermediate Holdings, LLC | PSKW Intermediate, LLC |
| 546 | PSKW Intermediate, LLC | Radnet, Inc. |
| 547 | Radnet, Inc. | Reverb Buyer, Inc. |
| 548 | Reverb Buyer, Inc. | Smile Doctors, LLC |
| 549 | Smile Doctors, LLC | Snoopy Bidco, Inc. |
| 550 | Snoopy Bidco, Inc. | SpecialtyCare, Inc. |
| 551 | SpecialtyCare, Inc. | Stepping Stones Healthcare Services, LLC |
| 552 | SpecialtyCare, Inc. | Surgery Centers Holdings, Inc. |
| 553 | Stepping Stones Healthcare Services, LLC | The Fertility Partners, Inc. |
| 554 | Surgery Centers Holdings, Inc. | The Fertility Partners, Inc. |
| 556 | The Fertility Partners, Inc. | The GI Alliance Management, LLC |
| 872 | MRI Software, LLC | Mitnick Purchaser, Inc. |
| 920 | Petco Health and Wellness Comp | Petco Health & Wellness Co, Inc. |
| 1082 | Gulf Stream Meridian 1, Ltd. | Gulf Stream Meridian 5, Ltd. |
| 1083 | Gulf Stream Meridian 5, Ltd. | Gulf Stream Meridian 7, Ltd. |
| 1084 | Gulf Stream Meridian 7, Ltd. | Gulf Stream Meridian IIIA, Ltd. |
| 1092 | OCP CLO 2020-22, Ltd. | OCP CLO 2021-22, Ltd. |
| 1123 | Athenahealth, Inc. | Minerva Merger Sub, Inc. |

The label of each context in the runs 545 to 556 and 1082 to 1084 names the NEXT printed entity (the label shifted by one position against the printed rows).
Which of the two documents (the printed row or the XBRL label) the filer got wrong cannot be settled from the warehouse; the page leads by the owner's ruling.
Rows 367, 872, 920, 1092, 1123 are not neighbour shifts (a different company, a truncated printed name, a one-digit difference in a CLO name). Where else the same
mechanism could touch: the label naming the page issuer of another position within 3 printed rows of the same table (`q_l11_a5_shift.sql`, an upper bound that
includes coincidences such as a repeated issuer): 14 of the 19 at 2022-09-30, and 44 positions over 19 fund quarters in all (Ares 13 over 7 quarters, BCRED 16
over 3, Apollo 11 over 7, HPS 4 over 2). Not fixed; no row was changed. The cached filing HTML was not grepped (the warehouse placement was enough for the verdict).

### 12.6 Rule ids that changed, and what keyed on them

Label_split rule ids (`q_l11_ids_label.sql`): Ares pipe rule `c5d84f3eb41eefbb` -> `e30f86851a3add6a` (pattern and separators);
BCRED `5b171ee8de6d3f72` -> `4015b4e76b87d335` and HPS `4b1028ff84c9a3cd` -> `a609f21a23bedb94` (cases added); Apollo `1e6f8f759038ecdd` -> `736cb2399225669d` (pattern).
Blue Owl and the other Ares rule are unchanged. Label_source rule ids: the five BCRED rules and the HPS rule changed (cases added); the others are unchanged
(`q_l11_ids_page.sql`).
Findings (id is md5 of fund, constraint, page rule key, label rule key; the key follows the pattern and part names, not the cases): the page keys and the BCRED
and HPS label keys are unchanged, so their finding ids are unchanged. Changed: Ares N4 `9d9f986de1f0a7d2` (140 positions) -> `22342b3dd3f21d26` (23); Ares N5
`5720e6bb977497da` -> `1b825b8b0263a1b3` (14); Apollo N4 `5598c51727a51b64` -> `3d2156a6e1b1f1bf` and `9c9a43263dced6dc` -> `f96f18c2497c2e05`; Apollo N5 `5e3f141bcc9e4e36` (440)
and `86448d6544e04897` (872) -> `422a6ec05df2131e` (836) and `502d408a0feac2ce` (348); Apollo N9 `d0bdfb3f8ad60b26` -> `baa8f6d189a8a648`. Gone: Blue Owl N4 `076a2ef84f7aef5b`
(11 positions). Blue Owl N4 `e7429fde75360b56` stays (23 -> 4 positions).
Residue worklist unit keys (they hold the covering rule id; `q_l11_ids_unit.sql`): in the frozen run `text_runs/2026-11-27_labels_run1` three of eight units changed
key: `00fecd97903c3835` (HPS, 5 labels) -> `f1d69d1d9b970053`; `3bd17321202ef46c` (BCRED, 1) -> `4bb4877ec1cb6159`; `e8d14d3747e63917` (Apollo, 10) -> `e13770affecbc5f8`. The other
five are unchanged. The run folder was not rewritten; its verdicts for those three units no longer match a key in the worklist.

### 12.7 Final test lines

Full build (`--threads 2`) `PASS=1421 WARN=139 ERROR=0 TOTAL=1560` (unchanged from the final fix wave; the moved ceilings are in sections 12.1 to 12.4); `warehouse/pytests` 386 passed (was 380: six new cases in `test_label_source_rules.py`); CI fixture build `PASS=986 WARN=5 ERROR=0 TOTAL=991`, unit step `PASS=106`, second build `PASS=66`, three name finding ids identical across two builds (all as before). The unit tests gained cases inside existing tests (bracket guard, asterisk), so the counts did not change.

### 12.8 What this cannot show

- That any name is right. The bracket guard, the comma and the asterisk rules make page and label agree more often; agreeing is consistency between two readings
  of text one filer typed.
- A1 publishes an issuer that is not a verbatim slice of the printed cell (the bracket is put back); `bracket_moved` says so, nothing more.
- A4's rate token is tuned to the 175 measured labels (graded untested); a label whose instrument holds letters, a plus sign and a digit would be cut.
- A5 shows the printed row and the facts agree with each other; it does not show which of page and label the filer got wrong.

### 12.9 Part B. Page placement after corrections for the positions a correction made published

What was built (controller ruling: the read stays as it is and has no path to corrections):
- Macro `page_name_read(pos)` (`macros/page_name_read.sql`): the page read of issuer and instrument from one printed row (rule by table signature and date,
  column, carry from the nearest issuer row above in the schedule with facts, cut with the L11 A1 bracket guard), moved unchanged out of `int_page_name_cell`.
  `int_page_name_cell` now gives it the published positions of `int_page_position` and adds the headings. One definition; pytest
  `test_page_read_has_one_definition` checks that neither model holds the carry or cut code itself.
- `int_page_name_cell` is unchanged row for row: 63,725 rows before (snapshot of `3d92917f`) and after, 0 rows in either `except all`
  (`q_l11b_page_cell_except.sql`).
- New model `int_name_corrected_page_cell` (after corrections, beside `int_name_corrected`): one row per position published after corrections with no row in
  `int_page_name_cell` (60; none of them is in `int_page_position`). Placement from the facts of the position's own context: every fact the filed layer places
  visibly; `one_row` only where all of them sit in one printed row, else `several_rows` or `not_placed` (no row). `placement_basis` says `fair_value` where the
  fair-value fact (macro `field_read`, the body of `int_field_read`, run on these contexts: `int_field_read` covers the role before corrections only) is among
  them, else `other_facts`. Then `page_name_read` on that row.
- `int_name_corrected`: such a position has `has_page_row` true, `page_row_found_by` `after_corrections` (`read` for the read's positions), status
  `page_row_after_corrections` (no correction) with reason `after_corrections_page` (or `_label_read`, `_whole_label`, `_withheld`, `_no_value` where the page
  gives none), the page value graded untested (`value_grade`), `page_value`, `page_rule_id`, `page_grade`, `label_value`, `label_rule_id`. A typed correction
  still wins (status corrected) and the page value stays beside it (`differs_from_page`). Every other row of the model is unchanged on the old columns: the
  `except all` against the snapshot finds only the 120 rows (60 positions x 2 fields) of these positions (`q_l11b_nc_diff.sql`).
- `int_name_corrected_constraint` gains `N4_issuer_page_label_corrected` and `N5_instrument_page_label_corrected` (flag): page against label on a row found
  after corrections, compared as the read compares (`name_difference`), not applicable for the read's positions. `int_name_corrected_finding` keys them with the
  page rule's key (new macro `name_page_rule_key`, the expression `int_text_name_finding` already used; its output is unchanged, `q_l11b_finding_key_same.sql`
  0 rows) and the label value's rule. `int_name_corrected_listing` lists unparsed labels on a row found after corrections as a unit of its own.

Placement of the 60 (`q_l11b_placed.sql`, `q_l11b_placed_rows.sql`): all 60 placed, 0 not placed.

| Fund | Positions | Placed (one_row) | By fair value | By other facts | Issuer own cell | Issuer carried | Not placed |
|---|---|---|---|---|---|---|---|
| Apollo | 50 | 50 | 6 | 44 | 30 | 20 | 0 |
| Ares | 10 | 10 | 10 | 0 | 0 | 10 | 0 |

The brief's "Ares 8: quantity on the position context, cost and fair value on a neighbouring context" did not hold for the context `int_row_corrected` names:
that context (the one the correction added) holds cost and fair value, both in the printed row the investigation named (2025-03-31 rows 1209, 1714, 1923,
1944). Every one of the 60 has all its visible facts in one row.

The 20 Apollo positions with a blank issuer cell take the issuer of the nearest issuer row above with facts (1 to 4 rows up). All 20 carried issuers are
contained in the position's label core (`q_l11b_carried20.sql`; consistency, not proof): PPL Equity LP 10 (2023-03-31 to 2025-09-30), Material Holdings, LLC
5, Transportation Insight Parent Company, LLC 2, Alpine Acquisition Corp II 2, Ultimate Baked Goods Midco LLC 1.

Whole-label issuers: 50 -> 0 (`baseline_int_name_corrected_whole_label_no_page_row`). Each of the 50 now publishes the printed issuer.

The 8 Ares corrected names against the printed row (`q_l11b_ares8.sql`): issuer 8 of 8 agree (the corrected issuer equals the printed one). Instrument 4 of 8
agree; 4 differ only by the loan ordinal the page does not print ("First lien senior secured loan 2" and " 3" against "First lien senior secured loan", both
quarters). The one Apollo corrected instrument (2024-09-30) agrees.

The label check (`q_l11b_counts.sql`, `q_l11b_n4_examples.sql`): N4 _corrected fails 52 (Apollo 50: every label is unparsed and compared whole, as the read
compares an unparsed label, kind `different`; Ares 2: the label typos "Cehntric Brands" and "gSunrun", the page prints "Centric Brands" and "Sunrun"). N5
_corrected passes 2 (Ares), not applicable elsewhere (Apollo's unparsed labels have no instrument part; the Ares 8 have no label read). N2 on the corrected
basis: 0 failures of 63,785.

Counts and ceilings (old -> new):

| Count | Old | New | Why |
|---|---|---|---|
| Positions published after corrections with no printed row (`name_no_page_row_max`) | Ares 10, Apollo 50 | 0, 0 | all 60 placed after corrections |
| Whole-label issuers (`baseline_max.int_name_corrected_whole_label_no_page_row`) | 50 | 0 | the page gives each an issuer |
| Unparsed ceiling Apollo `head_not_cut_no_page_row` | 50 | 0 (key removed) | the 50 have a row now |
| Unparsed ceiling Apollo `head_not_cut_page_row_after_corrections` | (none) | 50 | the label side still has no headings for them; total 285 unchanged |
| Corrected-basis findings | 1 (`2db0e3a1b4966870`, whole_label_no_page_row, 50) | 3 N4 _corrected: `21ef773475e647de` (Apollo, 35), `df4a9337863d8806` (Apollo, 15; the second Apollo page rule), `07a48464c847ef8d` (Ares, 2) | as above |
| Corrected-basis listing | 1 unit `9e0e6a2f1ce4c587` (label_unparsed_no_page_row, 50) | 1 unit `81d28f66f446ab59` (label_unparsed_page_row_after_corrections, 50) | same 50 labels, new kind |
| `cmp_name` `warehouse_whole_label_no_page_row` | Apollo issuer 50, instrument 49 (99 rows) | 0, 0 | see below |
| `cmp_name` Apollo issuer `not_yet_explained` | 2 | 3 | production "Transportation Insight Parent Company, LLC Transportation Insight Parent Company, LLC Investment" (2026-03-31) |
| `cmp_name` Apollo instrument `convention` / `production_instrument_keeps_label_tail` / `not_yet_explained` | 9 / 147 / 1 | 13 / 164 / 3 | new not_yet_explained: page "Preferred Equity - Equity Unit" against production "Preferred Equity - Preferred Unit" (2023-03-31); page "Common Equity - Equity Unit" against production "Preferred Equity - Equity Unit" (2025-06-30; the label also says Preferred) |
| `cmp_name` Ares issuer `production_keeps_label` | 140 | 142 | production keeps the two label typos; the page prints the names correctly |

`cmp_name` for the 60 (`q_l11b_cmp_sixty.sql`): Apollo issuer 49 equal + 1 not_yet_explained (were 50 whole label); Apollo instrument 27 equal, 4 convention,
17 production_instrument_keeps_label_tail, 2 not_yet_explained (were 49 whole label and 1 equal); Ares issuer 8 equal, 2 production_keeps_label (were 10
equal: the label typo, which production also holds, was the value before); Ares instrument 10 equal.

No rule changed (no wrapper, case or seed), so no rule id, read finding id or frozen residue unit key moved. The CI fixture's two positions a correction makes
published (c-27, c-91) are now placed after corrections: c-27 publishes the printed issuer "Sigma Corp" and its label's instrument is withheld (the fixture
fund's page rule has no instrument column, ruling 19; it was published from the label before); c-91's corrected issuer equals the printed one. Fixture var
`name_no_page_row_max` 2 -> 0.

Rulings made in part B (with the cost if wrong) are in the part B report (`.superpowers/sdd/2026-11-26-text-slice-l-plan/task-11b-report.md`).

What this cannot show: that the placed row is the right one (it is where the filer's inline document puts the facts); that a carried issuer is right (the
carry rule is the read's, never checked by a person; the label containing it is consistency); that the page or the label is right where they differ. No page
was read by a person.

### 12.10 Test lines after part B

Full build (`--threads 2`) `PASS=1430 WARN=138 ERROR=0 TOTAL=1568` (was 1421/139/0/1560: +8 nodes are the new model, its unit test `int_name_corrected_page_cell_placement`, four column tests on it and two on `int_name_corrected`; one warning fewer: `baseline_int_name_corrected_whole_label_no_page_row` 50 -> 0). `warehouse/pytests` 389 passed (was 386: three new tests in `test_text_models_no_production.py`; `test_cmp_name_ceilings.py` numbers 5 -> 6 and 3 -> 5, `docs/l9_not_yet_explained.csv` regenerated, 8 -> 11 rows). CI fixture build `PASS=994 WARN=5 ERROR=0 TOTAL=999` (was 986/5/0/991), unit step `PASS=107` (was 106), second build `PASS=66`, three name finding ids identical across two builds.

### 12.11 Fix round 1 (review `task-11-review.md`, fix list `task-11-fix-list.md`)

Before = the build of `31c565f8` (snapshots in `scratch/2026-11-29_l11f/*_before.parquet`, untracked); after = this round. No published name value
changed (`q_l11f_published.sql`: 0 values of 63,785 published positions x 2 fields; only `bracket_moved` changed, on 22 BCRED instrument rows, M1).

**Item 1, I1: Apollo heading word "Interest".** The Apollo label rule's rate text may start at the bare word `Interest`, only where a rate token
follows (`Term Loan Interest S+411, 1.00% Floor`: instrument `Term Loan`, rate text `Interest S+411, 1.00% Floor`). False-positive case `Common Equity -
Membership Interest` stays whole. Published Apollo label instruments ending in "Interest" (`q_l11f_interest.sql`): 34 (20 label_longer, 4 different, 10
agree) -> 12 (10 `Membership Interest`, agree, correct; 2 differ: `Delayed DrawInterest`, no space, not covered by the rule; `Revolver Interest` from a
label that prints `Interest Interest Rate`). M11 shapes, listed, not chased: no space before the token 2 label parts (`RevolverS+475,`); `DrawInterest` 1;
rate text holding a second copy of the label 1. Apollo instrument page against label: differ 1,184 -> 1,165, agree 6,651 -> 6,670. Old/new reason
`old_instrument_keeps_rate_text_no_heading` stays 170 (those labels were already counted; the old instrument already kept the rate text), its test regex
gains the bare `Interest`. `cmp_name` Apollo instrument causes: unchanged (the published values did not move; no `baseline_cmp_name_moved` warning).

**Item 3, ruling 39: trailing comma on label issuers.** BCRED: the rule pattern lets a comma end the core (left where `int_label` cut the row number:
`Kaseya, Inc., 1`) and declares `,` a separator; cases `Kaseya, Inc.,`, `Alera Group, Inc. ,`, false positives `Foo Inc.` and the inner comma of `Kaseya,
Inc.`, and a cut instrument losing only the comma. HPS keeps its pattern (0 such labels), so its rule id does not move. Apollo: the head may end in a
comma before the instrument (`Distributors SupplyHouse LLC, SupplyHouse LLC,  First Lien ...`: the inner comma stays). Label issuers ending in a comma
(`q_l11f_comma.sql`): BCRED 23 -> 0, Apollo 22 -> 0, other funds 0. Agreement rose on the label side only: BCRED issuer agree 15,407 -> 15,428 and
instrument 1,780 -> 1,781 (`Fidelity ... - Class I,`); Apollo issuer agree 7,587 -> 7,599 (this also nets the 9 agreeing unparsed labels of item 2).
`label_split_old_new_max` BCRED `old_pipe_cut_keeps_comma` 0 -> 24 (23 issuers + 1 cut instrument; the cause's test gained the instrument form).

**Rule ids and what keyed on them (items 1 and 3).** Label_split: BCRED `4015b4e76b87d335` -> `fdb80c26c5aa0bb6`; Apollo `736cb2399225669d` ->
`b8359ea4231e63ed`. No label_source rule changed. Read findings (`q_l11f_findings.sql`), old -> new (paired by fund, constraint and position count; the query lists ids only): BCRED N4 `25b74e529cbc88d5` -> `3ed02b746b0d81ac` (35),
`4d8d2b47fc3dbba0` -> `45d7c668c6f28ef4` (2), `82b2276908c6fdd3` (49) -> `78bfe05f384a2687` (28), `7911e91fe49d55be` -> `96f924a8514740a0` (37); BCRED N5
`c81983740c065058` -> `45880e2b5cf092f4` (10), `15d852e8964bde3e` (1) and `8451235ad631933c` (1) -> `d12806f077476ed3` (1; one of the two is the comma row, now agreeing); Apollo N4 `3d2156a6e1b1f1bf` (188) ->
`b3e53e2c4e03349c` (182), `f96f18c2497c2e05` (67) -> `034a07ba8186ba0a` (52); Apollo N5 `422a6ec05df2131e` (836) -> `87fbc96eaa731a7e` (817), `502d408a0feac2ce` ->
`f8f7f03fb739eb3d` (348); Apollo N9 `baa8f6d189a8a648` -> `0ed9c4c95e5e1a7e` (180). Read worklist unit keys (`q_l11f_ids.sql`): BCRED `4bb4877ec1cb6159` ->
`a1c932ac97c0949d`; Apollo `e13770affecbc5f8` -> `88b6ea985a1cc9c8` (no_fit), `867cf301f15056c3` -> `a662d10cc43e1ad7`, `bdeb5aa9578dcbbd` -> `8b04fb3abec2b7ae`,
`6cd31da0f3b74c77` -> `fa87809cb4b3ad67`, `530b678588c9383b` -> `2118ae1a7647e613`; BCRED unit `e6915b8c011de243` (instrument_differs punctuation_only, 1) gone. In the
frozen run `text_runs/2026-11-27_labels_run1`, the two units that already changed key in part A change again (BCRED, Apollo no_fit); the folder was not
rewritten.

**Item 2, controller ruling 38: N4 and N5 against a whole-label fallback.** Where the label is unparsed (no rule read it; its value is the whole core),
the read's pair is `not_compared` (`int_text_name_read` status; no difference kind, grade untested, the label value stays in `other_value`), N4/N5 (and N8,
which repeats N4 on carried issuers) are `not_applicable` with reason `label_unparsed_listed`, and nothing is held or found. Same on the corrected basis
(`int_name_corrected_constraint` N4/N5 `_corrected`). A label read by a rule that differs still fails (cases d1 and i9 in the read unit test: a split
label and an `issuer_only` label; q2 and q8 in the constraint tests). Applied whether or not the texts are equal: 15 published issuers whose page equals
the whole label (Apollo 9, Ares 6) lose the grade `checked` (they were agree). Tests: `int_text_name_unparsed_listed` (every such read row is a member of
a label_unparsed unit, none is held), `int_name_corrected_finding_complete` (every such corrected row is a listed row, and the listing kind
`label_unparsed_page_row_after_corrections` has as many rows as those constraint rows: answers M8).

Not applicable with reason `label_unparsed_listed`, per fund (`q_l11f_constraints.sql`): read N4 Blue Owl 5, BCRED 1, Apollo 189, Ares 35, HPS 5 (235, the
published unparsed labels with a printed row); read N8 Apollo 71, Ares 14; corrected N4 Apollo 50.

| Count | Old | New |
|---|---|---|
| Held rows (all) | 5,763 | 5,481 |
| Held N4 Blue Owl / BCRED / Apollo / Ares / HPS | 49 / 124 / 435 / 556 / 59 | 44 / 102 / 234 / 527 / 54 |
| Held N5 BCRED / Apollo | 12 / 1,184 | 11 / 1,165 |
| Read findings | 38 | 31 (gone, whole-label default key: Blue Owl `1a7604db9f551875` 5, BCRED `8135c21251de41e8` 1, Apollo `9826399ffc107a45` 61 and `bd9c90c67994598d` 119, Ares `8a982860f6f3811a` 29, HPS `e7c70b5d74c7b2cf` 5; the rest change id with the rules, above) |
| Corrected-basis findings | 3 | 1 (`07a48464c847ef8d`, Ares 2, the label typos); Apollo `21ef773475e647de` (35) and `df4a9337863d8806` (15) gone |
| N8 failures Ares / Apollo (`name_flag_max`) | 309 measured, ceiling 368 / 164 | 295 / 87 (ceilings 368 -> 295, 164 -> 87) |
| Worklist listing ceilings `cut_refused` / `instrument_differs` | 59 (measured 37 since A1) / 17 | 37 / 16 |

Agreement (`q_l11f_agreement.sql`, all quarters; issuer compared / differ, with the new column `not_compared`). The differ counts fall by the unparsed
labels: a change of definition, not better agreement. Blue Owl 10,527 / 49 -> 10,522 / 44 (not compared 5); BCRED 15,531 / 124 -> 15,530 / 102 (1;
the other 21 are the commas of item 3); Apollo 8,022 / 435 -> 7,833 / 234 (189); Ares 21,188 / 556 -> 21,153 / 527 (35); HPS 8,442 / 59 -> 8,437 / 54 (5).
Issuer agree % Apollo 94.58 -> 97.01, Ares 97.38 -> 97.51, BCRED 99.20 -> 99.34, Blue Owl 99.53 -> 99.58, HPS 99.30 -> 99.36: the rise is the definition
(fewer compared), except the BCRED and Apollo comma rows.

**Item 4, minors done.** M1 `bracket_moved` on the issuer row only (`int_text_name_read`, `int_name_corrected`; docs say so). M2 the narrower guard's
case `Foo (Bar - Series A (Voting) Units)` in the page unit test, the loader pytest and `int_label_split_cases` (not in the generator's cases, where it
would change the BCRED and HPS rule ids). It is NOT refused as the review expected: the tail keeps its inner bracket, so the guard does not move the
closing one, and `tail_is_name` refuses only a tail with no opening bracket before the closing one; the plain cut is made (issuer `Foo (Bar`). Recorded
as a known wrong cut; 0 page cuts and 0 dash-rule label cuts of this shape in the five funds (`q_l11f_unbalanced_cut.sql`). M5 stale seed sentence
deleted. M7 placement case t6 (fair value in one row, cost in another: `several_rows`). M9 clause in `int_name_corrected_applies`. M10 "27 equal" in
`dbt_project.yml`. M12 `_source_cut` docstring states the mark difference. M6 skipped: a fixture context a correction publishes with facts in two rows
needs a new context in the fixture XML and HTML, a correction row and new expectations in the roles, amounts and corrections tests: more than a small
change.

**Item 6.** The two Apollo `not_yet_explained` instruments are an owner item in the HANDOFF block (no change).

What this cannot show: that any name is right. Fewer findings after ruling 38 means fewer comparisons, not more agreement. No page was read by a person.

**Test lines after fix round 1.** Full build (`--threads 2`) `PASS=1431 WARN=138 ERROR=0 TOTAL=1569` (was 1430/138/0/1568: +1 test `int_text_name_unparsed_listed`; unit cases were added inside existing tests). `warehouse/pytests` 390 passed (was 389: one case in `test_label_source_rules.py`). CI fixture `PASS=995 WARN=5 ERROR=0 TOTAL=1000` (was 994/999), unit step `PASS=107`, second build `PASS=66`, two name finding ids identical across two builds (was three: the fixture N4 finding is gone under ruling 38).
