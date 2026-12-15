# Slice 6, S1: maturity from the printed column, design note

Written 2026-12-14 on branch `warehouse-slice-6`. Read-only: nothing was built, no model or seed changed. Basis for
every count: `target/warehouse.duckdb`, the full build of 2026-12-11 (the S0 basis). Queries are
`scripts/slice6/q_s1_*.sql`, run from `warehouse/` with `scripts/slice5/run_sql_db.py`. A count here is a count; it does
not show that a date is right. Anything marked "inferred" was not read in code or measured.

## 1. Recommendation in short

- Add a page read model, `int_text_maturity_read`, one row per position placed on one printed row.
- Feed it into the maturity reading as a second input inside macro `rate_reading_input` (and its use in macro
  `rate_reading`). The tag wins; the page fills only where no tagged date is read. This sits in the normalised layer,
  before corrections, so `int_field_normalised`, `int_field_corrected`, the corrections and `cmp_rate` see the page date
  without any change to them.
- Select the column with one global default rule (header "Maturity Date"), not per-fund wrapper rules.
- Month-only cells store the last day of the month (production's convention) with precision `month`.
- A finding model for page against tag (0 rows today).

## 2. Where the page read enters the value chain

### 2.1 What the graph allows (read in the models' `ref()` calls)

- The page layer depends on `int_field_read`: `int_page_position` reads the fair-value fact from `int_field_read`, and
  `int_text_cell` (macro `page_field_fact`) reads `int_field_read` too. So option (b), feeding the page into
  `int_field_read`, is a cycle.
- Nothing in the page layer reads `int_field_rule`, `int_rate_normalised`, `int_field_normalised` or anything after them
  (`int_page_*`, `int_text_cell`, `int_source_row`, `int_context_feature`, `int_role_*` checked). So a page model may
  feed any model from `int_field_rule` on without a cycle. dbt parse will confirm at build time.
- `int_text_rate_read` (the printed rates) reads `int_field_normalised` and is read by nothing in the value chain. That
  is why printed rates do not reach `int_field_corrected` today.

### 2.2 Why not option (a), a separate model beside `int_field_corrected`

- `cmp_rate` compares `int_field_corrected`. A page date held only in a side model never reaches the comparison, so
  `printed_maturity_not_read` would not move unless `cmp_rate` is rewritten to read a second source.
- The 11 maturity corrections (9 published, 2 not; `q_s1_corrections.sql`) are applied in `int_field_corrected`
  against `int_field_normalised`. Beside the chain, they would be applied against an empty value and then need a second
  precedence rule against the page date.

### 2.3 Why inside `rate_reading_input`, not in `int_rate_normalised` alone

The rate reading runs four times through the same macros:

| Caller | Macro calls | What breaks if only `int_rate_normalised` gets the page |
|---|---|---|
| `int_rate_normalised` | `rate_normalised` -> `rate_reading_input`, `rate_reading` | - |
| `int_field_reread` (run raw) | `rate_normalised` | `tests/int_field_reread_raw_equals_normalised.sql` fails on filed positions re-read for a step-filed correction |
| `int_rate_corrected_input` (before, corrected) | `rate_reading_input` twice | `tests/int_rate_corrected_before_equals_normalised.sql` fails; worse, `int_field_corrected` step reading_input sees `rerun_value_date` (no page) differ from `value_date_normalised` (page) and silently blanks the maturity on every position with a rate-input correction |

So the page read must be an input of `rate_reading_input`, passed by every caller. Recommended form: a fifth argument
`printed_date_rel`, as `tag_cell_rel` is passed today, so each caller's own SQL holds `ref('int_text_maturity_read')`
(MODEL_MAP lists only `ref()` calls written in a model's SQL; a ref buried in a macro would not show).

### 2.4 Why not resolve the page rule in `int_field_rule`

Possible (no cycle), but `field_rule` is called six times (`int_field_rule`, `int_field_reread` twice,
`int_rate_normalised` for takers, `int_rate_corrected_input` twice) and has nine unit tests. Tag-wins would need an
exclusive `applies_to` (page only where no tagged date), plus the column choice repeated in two places. The page model
already has to choose the column by rule, so it carries the rule id itself, as `int_text_reference_rate_read` does.
Cost: `int_field_rule` still says `no_rule` for maturity on the rows the page fills; the rule that gave the value is on
the `int_field_normalised` row. State this in both headers.

### 2.5 The maturity branch of `rate_reading` (CTE `scaled`)

New input columns per position from `rate_reading_input`: `md_page_rule_id`, `md_page_status`, `md_page_date`. Order:

1. The tag rule won (`resolution = 'rule'`, `as_filed`, `gd_maturity_date`): as today. The page is not used.
2. No tag rule and the tag is absent (`md_state = 'absent'`; today every non-Apollo row, `q_s1_tag_states.sql`):
   - page `read`: status normalised, `value_date` = page date, `action` `read_printed_date`, `rule_id` = the page rule,
     reason `applied`.
   - page `not_a_date`: unresolved, reason `printed_not_a_date`, rule id the page rule. Today 0 rows.
   - page `out_of_range`: unresolved, reason `printed_date_out_of_range`. Today 7 rows (section 4.3).
   - page `not_applicable` ("N/A"): absent, reason `printed_not_applicable`, rule id the page rule. 1,173 rows.
   - page `column_not_found`, `cell_empty`, or no page row: as today (absent, `no_fact`).
3. Tag unresolved (none today): stays unresolved. The page does not break a tie; the finding shows the page beside it.

The page date must not feed `int_context_feature.has_maturity` (the "debt term fact" of `par_tagged_as_units`). It
does not under this design: `int_context_feature` is untouched.

### 2.6 Corrections

The 11 `maturity_date` corrections (BCRED 9, Blue Owl 2) all equal the page date under the last-day convention
(`q_s1_corrections.sql`, `q_s1_page_vs_held.sql`). With the page in `int_field_normalised` they become
`no_op|equal_to_normalised` (int_correction_application, the existing maturity branch), the position keeps the page
date and status normalised. Corrections still apply where they differ. The two Blue Owl `maturity_precision`
corrections (deferred, `field_not_held`) say `month`, the same as the page.

### 2.7 Precision

The chain has no precision column: `int_field_normalised`, `int_field_corrected` and `int_field_classed` carry
`value_date` only (and `int_field_classed` drops even that). `fact_observation.maturity_precision` comes from production.

Recommended: a small pipeline model `int_maturity_precision` (folder `corrections`, after `int_field_corrected`), one
row per position with a maturity: `month` or `day` from `int_text_maturity_read` where the corrected row's `rule_id` is
the page rule and no correction set it; `day` where the tag rule gave it or a correction set it (production's correction
store writes YYYY-MM-DD); null where there is no date. S2 unions it as field `maturity_precision`, so S2 stays free of
logic. Alternative: a `value_precision` column through the chain (macros `amount_normalised`, `rate_reading`,
`int_field_reread`, `int_rate_corrected`, `int_field_corrected`; the union in `int_field_normalised` is positional, so
both halves change). Correct but about six files for one field.

## 3. Rule as data: one global default

### 3.1 Evidence

- Every maturity header of the five funds is the same text: "Maturity Date", signature `maturitydate`, no sub-header.
  3,146 columns in 77 filings; no other header contains "matur" (`q_s1_headers.sql`).
- Every filing with published positions has such a column (77 of 77, `q_s1_filing_cover.sql`).
- Reference-rate columns are per fund (`wrapper:reference_rate_columns`, six rules) because their headers differ
  ("Reference", "Interest", "Ref. Rate", "Reference Rate and Spread", `q_s1_refrate_column_rules.sql`). Maturity
  headers do not differ.
- Production uses one global header rule for every filer: `"maturity_date": {"header": r"(?i)maturity"}`
  (`pipeline/bdc_xbrl_html_bridge.py:403`).

### 3.2 Form

- `seeds/field_rule_default.csv`: `gd_maturity_date_printed, maturity_date, printed_column, read_printed_date,
  Maturity Date, 10`. Match on exact `page_signature(parameter)` against `header_signature` or the sub-header's
  signature (the `int_text_reference_rate_read` rule), not a regex on "maturity". A filer printing another header gets
  `column_not_found`, visible in counts, instead of a wrong column.
- `seeds/reading_action.csv`: `read_printed_date, maturity_date, 6, maturity_date` (built_early_for_field makes macro
  `action_is_built` true; `tests/int_field_normalised_names_rule.sql` needs the rule in `field_rule_default` and a built
  action, both satisfied). A new action because `read_printed_column` has target `reference_rate`.
- `seeds/_seeds.yml`: `field_rule_default.applies_to` accepted values gain `printed_column`.
- `field_rule` reads every `field_rule_default` row, but its `applicable` CTE gives `false` for an unknown `applies_to`,
  so the new row never competes with `gd_maturity_date` (read in `macros/field_rule.sql`). Say so in the seed note.
- A fund override (a wrapper rule, target `maturity_date`, action `read_printed_date`) would need a loader key in
  `readings_loader/wrappers.py`. Not needed for the five funds; not proposed now.
- Contradiction to note: the comment in `macros/field_rule.sql` (CTE `default_rule`) says "a global default reads only
  tagged values". This rule reads a printed column. The comment must change, and the owner may want to rule on it.

## 4. Date parsing

### 4.1 Formats (`q_s1_formats.sql`, published positions, `int_text_cell` of the `maturitydate` column)

| Fund | Pattern | Precision | Positions |
|---|---|---|---|
| Ares | `99/9999` | month | 14,681 |
| Ares | `9/9999` | month | 973 |
| Ares | `9/9/9999`, `99/9/9999` | day | 3 |
| BCRED | `9/99/9999`, `99/99/9999`, `9/9/9999`, `99/9/9999` | day | 14,467 |
| Blue Owl | `99/9999`, `9/9999` | month | 7,330 |
| Blue Owl | `N/A` | - | 926 |
| Apollo | four m/d/yyyy patterns | day | 7,781 |
| Apollo | `N/A` | - | 247 |
| HPS | four m/d/yyyy patterns | day | 8,147 |

No cell has two cells joined (`n_cells` 1 everywhere). Totals equal S0 section 3.

### 4.2 Parse

- `regexp_full_match(trim(text), '\d{1,2}/\d{1,2}/\d{4}')` -> `try_strptime(text, '%m/%d/%Y')`, precision `day`.
- `regexp_full_match(trim(text), '\d{1,2}/\d{4}')` -> `last_day` of that month, precision `month`.
- `upper(trim(text)) = 'N/A'` -> `not_applicable`.
- Anything else, or a pattern that does not make a date (2/30/2027) -> `not_a_date`.
- Year below 1950 or 2099 and above -> `out_of_range` (production's bounds, below).
- Two-digit years (m/d/yy, mm/yy) are not read. None on the five funds. Production reads them
  (`bdc_xbrl_html_bridge.py` `_FULL_DATE_RE`, `_MMYY_RE`); revisit when widening.

### 4.3 Production's convention (read in code)

- A month-only printed maturity is stored as the last day of the month: `_last_day`
  (`pipeline/bdc_xbrl_html_bridge.py:59-62`), used for `m/yyyy` in `_extract_row_dates` (lines 64-94) and for MM/YY in
  `_parse_field_value` (lines 518-533). The identifier-text path does the same:
  `strftime(last_day(TRY_STRPTIME(_text_maturity_month_raw, '%m/%Y')), '%Y-%m-%d')` (`pipeline/staging_bdc.py:3054-3057`).
  `pipeline/financial_conventions.py:285` takes `last_day` again for precision `month`.
- Bounds: dates with year < 1950 or >= 2099 are dropped (`bdc_xbrl_html_bridge.py:64-94`, `staging_bdc.py:3024-3030`;
  2099 is the perpetual sentinel).
- A header-confirmed maturity before the report date is downgraded to `validation_needed`, so not stored
  (`apply_maturity_signature`, `bdc_xbrl_html_bridge.py:639-648`).
- Production's precision label: page-sourced dates carry `maturity_precision = 'unknown'`, source
  `ixbrl_field_status` (`q_s1_prod_precision.sql`: Ares 14,560 rows, Blue Owl 6,907, BCRED 22,361, HPS 8,253 all
  `unknown`; Apollo tagged rows `day`; Blue Owl 2 rows `month`, the precision corrections). The cause is in
  `financial_conventions.py:268-276`: a precision is inferred only from the raw tag text or for sources `xbrl_field`,
  `nport`, `printed_page`. So production's precision cannot be compared; `cmp_rate` already does not compare it.
- Of Ares's 14,560 production dates, 14,557 are a month's last day; the other 3 are the three full-date cells.

### 4.4 Cells outside the bounds or before the report date (`q_s1_odd_dates.sql`)

- Out of range, 7 published: Ares McLaren warrants "8/2100" (4 rows), BCRED Sixth Street CLO XXII subordinated notes
  "4/22/2125" (3 rows). Proposed: unresolved, `printed_date_out_of_range`. Production drops them. Whether 2125 is a
  misprint is not known.
- Before the report date, stored: 73 over all positions (`q_s1_expected.sql`): Ares 62 (matured loans still held:
  Center for Autism, ADF, Visual Edge, NAS, ...), BCRED 1, Blue Owl 1 unpublished, HPS 3, Apollo 6 (tagged, already
  counted today). Stored as printed, as the tag rule does for Apollo; production withholds them (4.3).

## 5. Page against tag

`q_s1_page_vs_held.sql`, last-day parse:

| Fund | Held today | Page against held |
|---|---|---|
| Apollo | 7,779 tagged | 7,779 equal |
| BCRED | 9 by correction | 9 equal |
| Blue Owl | 2 by correction | 2 equal |

S0 reported 1 Blue Owl difference. That was the S0 query's parse (`%m/%Y` gives the first of the month); with the last
day it is equal. No row differs today, so the finding model starts empty.

Finding model `int_maturity_page_finding` (kind `finding`) with detail `int_maturity_page_differs` (kind
`finding_detail`), folder `findings`:

- Detail rows: positions where the tag is read and the page is `read` and the dates differ (by day for a day cell, by
  month for a month cell: a month cell never contradicts a tag in the same month), constraint
  `page_date_differs_from_tag`; and positions with a read tag whose page cell is `not_a_date` or `out_of_range`,
  constraint `page_not_a_date_beside_tag`. Reads `int_field_read` and `int_text_maturity_read` only; no production
  file, value or id.
- One finding per fund and constraint: `finding_id = left(md5(cik || '|' || constraint_name), 16)`; `positions`,
  `first_report_date`, `last_report_date`, `example` (tag date, page text, accession, context).
- `ledger_finding_sources` entry: `report_date 'null'`, summary as the text findings, `seen_num ['positions']`,
  `seen_text ['example']`.
- Not included: corrections that differ from the page (0 today). Add as a third constraint if wanted.

## 6. The 60 unplaced positions and the 23 dateless loan rows

### 6.1 The 60 (`q_s1_unplaced.sql`)

All 60 are positions that corrections make (`int_row_corrected.row_reason` not `filed`). `int_page_position` covers
only `int_source_row` positions with a read fair-value fact, so they have no page row.

| Fund | row_reason | Positions | Maturity held | Production holds one |
|---|---|---|---|---|
| Ares | correction_adds_row | 8 | 0 | 0 |
| Ares | correction_supplies_term | 2 | 0 | 2 |
| Apollo | correction_supplies_fair_value | 44 | 12 (tag) | 12 |
| Apollo | correction_supplies_term | 6 | 0 | 6 (identifier text) |

Treatment: not read in S1. They keep their `cmp_rate` causes (Ares 2 `printed_maturity_not_read`, Apollo 6
`identifier_text_not_read`). Placing promoted rows (for example through `int_correction_fair_value_cell`) is separate
work.

### 6.2 The 23 loan rows with no date (`q_s1_loan_no_date.sql`)

- Ares 18 with no cell: 13 "CFC Funding LLC, Loan instrument units" (one per quarter, 2023-09-30 to 2026-09-30), 4
  revolvers or term lines (three at fair value 0, Neptune Bidco 49.8m), and 1 row (Service Logic, 2023-03-31) in a
  table with no maturity column, where production holds 2027-10-31 by its heuristic row scan.
- Blue Owl 5 "N/A": Pluralsight 2024-09-30 (3 rows), Walker Edison 2026-03-31 (2 rows).
- Production holds no date for 22 of the 23.

Treatment: absent (`printed_not_applicable` for N/A, `no_fact` for no cell), as for every other row. The owner ruling
names equity rows; it does not say what N/A on a loan row is. Owner question: absent, or unresolved with a reason. The
distinct reason lets S4/S5 pick these rows up either way.

## 7. Tests and ceilings that move

All counts predicted by query, not by a build.

| Test or ceiling | Today | After | Direction | Query |
|---|---|---|---|---|
| `cmp_rate_detail_max` published maturity `needs_store_not_loaded\|printed_maturity_not_read` | 44,000 | 3 | down | `q_s1_cmp_predict.sql`, `q_s1_still_empty.sql` |
| `cmp_rate_detail_max` unpublished maturity `printed_maturity_not_read` | 8,082 | 0 | down | `q_s1_cmp_predict.sql` |
| `cmp_rate_detail_max` published maturity `identifier_text_not_read` | 7 | 6 | down | `q_s1_cmp_predict.sql` |
| `cmp_rate_max` published maturity `not_yet_explained` | 0 | 141 unless new causes | up | `q_s1_prod_empty.sql`, `q_s1_prod_empty_past.sql` |
| `cmp_rate_max` unpublished maturity `not_yet_explained` | 0 | 2,385 unless new causes | up | same |
| `baseline_int_field_normalised_maturity_before_report_date` | 6 | 73 | up | `q_s1_expected.sql` |
| `correction_outcome_max` `applied\|` | 1,752 | 1,741 | down | `q_s1_corrections.sql` |
| `correction_outcome_max` `no_op\|equal_to_normalised` | 126 | 137 | up | `q_s1_corrections.sql` |
| `corrected_rate_changed_max` `maturity_date` (published) | 9 | 0 | down | `q_s1_corrections.sql` |
| `int_field_normalised_unresolved_other` | 0 | 7 unless the pair is declared | up | `q_s1_expected.sql` |

New `cmp_rate` outcomes on `maturity_date` (`q_s1_cmp_predict.sql`): published equal 7,044 -> 51,042; production_empty
0 -> 141; unpublished equal 2 -> 8,084, production_empty 0 -> 2,385. No `differs` row is predicted.

The production_empty rows need cause rules in `cmp_rate` (its closed list; every maturity cause ceiling is 0 today):

| Rows | Basis | What they are | Proposed cause |
|---|---|---|---|
| 62 published, 1 unpublished | page date before the report date | production withholds a past-dated printed maturity (`apply_maturity_signature`) | `convention\|past_dated_printed_maturity_withheld` |
| 2,384 unpublished | BCRED 970 in its two 2022 filings, Blue Owl 1,414 in seven filings 2023-03-31 to 2024-09-30 | whole tables production fills none of (`q_s1_prod_empty_filing.sql`); inferred to be JV or subsidiary schedules production's bridge does not overlay; not read in production code | to be decided after reading the bridge; `not_yet_explained` until then |
| 79 published | 2 to 26 rows in 13 filings where production fills the rest | production's row match missed them; not examined | `not_yet_explained` until looked at |

Unchanged (read layer untouched): `int_field_read_unresolved_maturity_date`, `int_field_read_maturity_not_a_date`,
`int_field_read_ten_rows_per_position`, `int_field_read_status_columns`.

Must still pass, by design:
- `int_field_reread_raw_equals_normalised`, `int_rate_corrected_before_equals_normalised` (every caller passes the page
  read; 2.3).
- `int_field_normalised_names_rule` (rule in `field_rule_default`, action built; 3.2).
- `cmp_rate_key_and_cause`, `int_correction_applied_changes_field`, the ledger id test (313 ids; the new finding model
  adds 0 rows).
- `ci_fixture_expected_rates`: the fixture's HTML has no "maturity" text (grep of `ci/fixture/raw/bdc_html`), so no
  page date is expected there. Inferred; confirm with `ci/run_fixture_build.py`.

Unit tests needing a new `given` (project practice gives every ref, often `rows: []`): the two on
`int_rate_normalised` (`_read.yml`, lines 2587 and 2725). `int_rate_corrected`'s unit test mocks
`int_rate_corrected_input`; the new columns default to null and the page branch stays off. Whether dbt 1.12 fails on an
unmocked ref was not checked; the practice makes it moot.

Plan rule conflict: "a ceiling is never raised" against four rises above. Two are bookkeeping pins
(`no_op|equal_to_normalised`, `unresolved_other` if declared), one is a value doubt S0 marked for S7
(`maturity_before_report_date`), one is comparison (`not_yet_explained`). Each needs a recorded cause or a decision to
move its S7 treatment into S1.

## 8. Build task list

1. **Seeds.** `field_rule_default.csv` row `gd_maturity_date_printed` (3.2); `reading_action.csv` row
   `read_printed_date`; `_seeds.yml` accepted value `printed_column`. Then
   `.\warehouse\dbt.ps1 seed --select field_rule_default reading_action`.
2. **`models/intermediate/rates_text/int_text_maturity_read.sql`**, `config.meta.kind: pipeline`, entry in
   `_rates_text.yml`. Not in `checks/`: a pipeline model may not read a `check` model, and this one feeds published
   values (`scripts/model_map.py` rules). Reads `int_page_position` (one_row), `int_page_column`, `int_text_cell`,
   `field_rule_default`. Columns: accession, context_id, cik, report_date, is_published, table_index, row_index,
   col_start, rule_id, n_columns_named, cell_text, value_date, precision, status (`column_not_found`, `cell_empty`,
   `not_applicable`, `read`, `not_a_date`, `out_of_range`). Tests: unique (accession, context_id); accepted_values on
   status and precision; `value_date` not null exactly when status `read`.
   Unit test: m1 "10/2028" -> read, 2028-10-31, month; m2 "4/12/2028" -> read, day; m3 "N/A" -> not_applicable; m4
   "8/2100" -> out_of_range; m5 "TBD" -> not_a_date; m6 a table without the column -> column_not_found; m7 a date in the
   "Acquisition Date" column of a row whose maturity cell is empty -> cell_empty, NOT read (the must-not row).
3. **Macro `rate_reading_input`**: fifth argument `printed_date_rel`, left join on (accession, context_id), columns
   `md_page_rule_id`, `md_page_status`, `md_page_date`. Macro `rate_normalised` passes it through.
4. **Macro `rate_reading`**, CTE `scaled`: the maturity branch of 2.5; header list of reasons gains
   `printed_not_a_date`, `printed_date_out_of_range`, `printed_not_applicable`.
5. **Callers** pass `ref('int_text_maturity_read')`: `int_rate_normalised`, `int_field_reread`,
   `int_rate_corrected_input` (both calls). Headers of `int_rate_normalised` and `int_field_rule` say the page fills
   maturity where no tagged date is read.
6. **`int_rate_normalised` unit tests**: add the `given`; add one case each: tag and a different page date (tag wins),
   no tag and a page date (read_printed_date, page rule id), no tag and N/A (absent), no tag and 8/2100 (unresolved).
7. **`models/intermediate/corrections/int_maturity_precision.sql`**, kind `pipeline` (2.7), or the column alternative
   if preferred. Test: precision not null exactly when the corrected maturity has a date.
8. **Findings**: `models/intermediate/findings/int_maturity_page_differs.sql` (kind `finding_detail`) and
   `int_maturity_page_finding.sql` (kind `finding`), yml in `findings/`; entry in `macros/ledger.sql`
   `ledger_finding_sources`. Unit test: tag 2028-01-15 against page "1/16/2028" -> flagged; tag 2028-10-15 against page
   "10/2028" -> not flagged; equal dates -> not flagged. Test: every detail row in exactly one finding.
9. **`cmp_rate`**: cause rule `convention|past_dated_printed_maturity_withheld` (production empty, this layer's action
   `read_printed_date`, date before the report date); a ceiling per new detail in `cmp_rate_detail_max`; unit-test row
   for it. Decide the 2,384 and 79 rows (section 7) before pinning.
10. **`dbt_project.yml`**: new counts with their cause: the table of section 7; declare
    `maturity_date|printed_date_out_of_range` in `normalised_unresolved_declared` with its own test and ceiling 7 (or
    decide the out-of-range treatment differently).
11. **MODEL_MAP**: `.venv\Scripts\python.exe scripts\model_map.py`, then `--check`.
12. **Build, selective**: from the repository root,
    `.\warehouse\dbt.ps1 build --select "int_text_maturity_read+" "field_rule_default+" "reading_action+" --exclude "resource_type:unit_test"`,
    then the unit tests of the changed models:
    `.\warehouse\dbt.ps1 test --select "int_text_maturity_read int_rate_normalised int_maturity_page_finding int_maturity_page_differs cmp_rate,resource_type:unit_test"`
    (selector syntax to check against `dbt.ps1`). `field_rule_default+` reaches nearly the whole graph after
    `int_field_rule`; that is the honest downstream of a seed change. Then `ci/run_fixture_build.py` and
    `pytest pytests` (model map, ledger list).

### Expected counts after the build

`q_s1_count_vs_prod.sql`, published positions with a maturity in `int_field_corrected`:

| Fund | Published | Today | After | Production (cmp_rate published rows, excluded quarters out) |
|---|---|---|---|---|
| Ares | 21,201 | 0 | 15,653 | 14,560 |
| BCRED | 15,530 | 8 | 14,464 | 14,406 |
| Blue Owl | 10,527 | 1 | 7,330 | 6,908 |
| Apollo | 8,084 | 7,791 | 7,793 | 7,043 |
| HPS | 8,442 | 0 | 8,147 | 8,134 |
| Total | 63,784 | 7,800 | 53,387 | 51,051 |

The four non-Apollo funds: about 45,600 after against production's 44,008 (the plan's "about 44,000"). Our counts
include the excluded 2026-09-30 quarters; production's column does not.

Over all filed positions in `int_field_normalised` (`q_s1_expected.sql`): normalised maturity 7,779 -> 63,844 (page day
31,669, page month 24,396, tag 7,779); out of range 7; N/A 1,173; no cell or unplaced 9,471.

## 9. What this note does not show

- That any page date is right. Equal to production means both read the same cell.
- Why production leaves the 2,384 unpublished and 79 published rows empty (section 7). Inferred, not read.
- Whether "4/22/2125" is a misprint.
- dbt behaviour on an unmocked ref in a unit test (followed project practice instead).
- That the CI fixture has no maturity column (grep only).
- That the build is cycle-free (read in `ref()` calls; dbt parse not run).

## Built 2026-12-14

Built on `warehouse-slice-6`, not committed. Basis: `target/warehouse.duckdb` after the selective build below.

### What was added and changed

New:
- `models/intermediate/rates_text/int_text_maturity_read.sql` (kind pipeline; entry and unit test in `_rates_text.yml`).
- `models/intermediate/corrections/int_maturity_precision.sql` (kind pipeline; entry in `_corrections.yml`). Columns
  `precision` (day, month) and `source` (correction, printed_page, tag).
- `models/intermediate/findings/int_maturity_page_differs.sql` (finding_detail), `int_maturity_page_finding.sql`
  (finding), `_maturity_page.yml` with a unit test. Listed in `macros/ledger.sql` `ledger_finding_sources`. Read
  `int_field_read` and `int_text_maturity_read` only.
- Tests: `tests/int_text_maturity_read_keys.sql` (key, a row per placed position, date and precision exactly when read),
  `tests/int_maturity_precision_complete.sql`, `tests/int_maturity_page_finding_covers_detail.sql`.
- Queries: `scripts/slice6/q_s1_after_maturity.sql`, `q_s1_after_cmp.sql`, `q_s1_after_finding.sql`,
  `q_s1_after_other.sql`.

Changed:
- Seeds: `field_rule_default.csv` row `gd_maturity_date_printed`; `reading_action.csv` row
  `read_printed_date,maturity_date,6,maturity_date`; `_seeds.yml` accepted value `printed_column`.
- Macros: `rate_normalised.sql` (fifth argument `printed_date_rel`; columns `md_page_rule_id`, `md_page_status`,
  `md_page_date`), `rate_reading.sql` (CTE `maturity_page`, the maturity branch of 2.5, header), `field_rule.sql` (the
  "a global default reads only tagged values" comment now names this rule).
- Callers pass `ref('int_text_maturity_read')`: `int_rate_normalised`, `int_field_reread`, `int_rate_corrected_input`
  (both runs). Headers of `int_rate_normalised` and `int_field_rule` updated.
- `cmp_rate.sql`: causes `convention|past_dated_printed_maturity_withheld` and
  `not_yet_explained|printed_maturity_production_empty` (production empty, action `read_printed_date`; the first where the
  date is before the report date). Also `printed_maturity_not_read` now requires `outcome = 'new_empty'`: without it a
  page date that differs from production's printed date would be labelled "not read". 0 such rows; a unit test
  (`cmp_rate_printed_maturity_causes`) covers both new causes and this guard. Detail tests added in `_compare.yml`.
- `_read.yml`: the given `int_text_maturity_read` on the two `int_rate_normalised` unit tests; new unit test
  `int_rate_normalised_printed_maturity`; baseline test for `maturity_date|printed_date_out_of_range`.
- `dbt_project.yml`: ceilings below; `maturity_date|printed_date_out_of_range` added to `normalised_unresolved_declared`.

Two things the note missed, found by the build:
- The closed list of reasons on `int_field_normalised.reason` (accepted_values in `_read.yml`) did not hold the new
  reasons: the first build failed it with 2 values and skipped 856 nodes. The three reasons of 2.5 were added
  (`printed_not_a_date`, `printed_date_out_of_range`, `printed_not_applicable`).
- `int_rate_corrected`'s unit test mocks `int_rate_corrected_input` in SQL format, so the new columns are not filled
  with nulls (note section 7 said they would be): it failed with a binder error. The three columns were added to its
  fixture as nulls.

### Counts that moved

All equal to the note's predictions.

| Count (ceiling var) | Before | After | Cause | Query |
|---|---|---|---|---|
| `cmp_rate_detail_max` published maturity `needs_store_not_loaded\|printed_maturity_not_read` | 44,000 | 3 (Ares) | falls: page read | `q_s1_after_cmp.sql` |
| `cmp_rate_detail_max` unpublished maturity `needs_store_not_loaded\|printed_maturity_not_read` | 8,082 | 0 | falls | same |
| `cmp_rate_detail_max` published maturity `needs_store_not_loaded\|identifier_text_not_read` | 7 | 6 | falls | same |
| `cmp_rate_detail_max` published maturity `convention\|past_dated_printed_maturity_withheld` (new) | - | 62 (Ares 58, BCRED 1, HPS 3) | rise: production withholds a printed date before the report date | same |
| `cmp_rate_detail_max` unpublished, same detail (new) | - | 1 (Blue Owl) | same | same |
| `cmp_rate_detail_max` published maturity `not_yet_explained\|printed_maturity_production_empty` (new) | - | 79 (BCRED 57, Blue Owl 11, HPS 10, Ares 1) | rise: not examined | same |
| `cmp_rate_detail_max` unpublished, same detail (new) | - | 2,384 (BCRED 970, Blue Owl 1,414) | rise: whole tables production fills none of; not examined | same |
| `baseline_max` `int_field_normalised_maturity_before_report_date` | 6 | 73 | rise: past-dated printed dates stored as printed | `q_s1_after_other.sql` |
| `baseline_max` `int_field_normalised_unresolved_maturity_date_printed_date_out_of_range` (new, declared) | - | 7 (Ares 4, BCRED 3) | rise: out of range unresolved | `q_s1_after_maturity.sql` |
| `correction_outcome_max` `applied\|` | 1,752 | 1,741 | falls: 11 maturity corrections equal the page | `q_s1_after_other.sql` |
| `correction_outcome_max` `no_op\|equal_to_normalised` | 126 | 137 | rise: the same 11 | same |
| `corrected_rate_changed_max` `maturity_date` | 9 | 0 | falls | build test |

The `cmp_rate_max` not_yet_explained cause ceiling for maturity stays 0: the new rows carry their own detail ceiling.

Other measures (no ceiling):
- `cmp_rate` maturity: published equal 7,044 -> 51,042, production_empty 0 -> 141, both_empty 9,686 -> 9,545; unpublished
  equal 2 -> 8,084, production_empty 0 -> 2,385, both_empty 2,656 -> 271. No `differs` row.
- `int_field_normalised` maturity: normalised 7,779 -> 63,844, absent `no_fact` 66,716 -> 9,471, absent
  `printed_not_applicable` 1,173, unresolved `printed_date_out_of_range` 7, `printed_not_a_date` 0.
- `int_text_maturity_read`: read day 39,448, read month 24,396, not_applicable 1,173, out_of_range 7, cell_empty 7,167,
  column_not_found 2,304, not_a_date 0.
- `q_s1_count_vs_prod.sql`, published positions with a maturity: Ares 15,653, BCRED 14,464, Blue Owl 7,330, Apollo
  7,793, HPS 8,147, total 53,387. Equal to the prediction per fund.
- Precision (`int_maturity_precision`, published): Ares month 15,650 and day 3; Blue Owl month 7,330; BCRED, HPS and the
  2 Apollo page rows day; Apollo tag 7,791 day.
- Page finding: 0 rows (detail 0). Ledger: 313 rows from the other checks, same ids as before the build (md5 of the
  sorted ids `c404bb5e5627bb49fd729bd04dcd0e44` before and after; `q_s1_after_finding.sql`).

### Verification

- `dbt parse`: no cycle (before and after the models were added).
- Seeds: `dbt seed --select field_rule_default reading_action`: PASS=2.
- Build 1, `build --select "int_text_maturity_read+" "field_rule_default+" "reading_action+" --exclude
  "resource_type:unit_test"`: `PASS=93 WARN=17 ERROR=1 SKIP=856 TOTAL=967` (the reason list above).
- Build 2, same selection after the fix: `PASS=861 WARN=106 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=967` (7 min 38 s).
- Unit tests of the changed models, then all unit tests (`test --select resource_type:unit_test`): first run 9 of 10
  passed (the `int_rate_corrected` fixture above); after the fix `PASS=163 WARN=0 ERROR=0 TOTAL=163`.
- `scripts/model_map.py`: wrote MODEL_MAP.md (232 models); `--check`: current. It reports 21 problems, all
  `outside_readers` not naming the S0 scripts `scripts/slice6/s0_rule_coverage.py` and `s0_test_table.py` (committed
  before S1; none concerns an S1 model).
- `pytest pytests`: `2 failed, 740 passed`. Both failures exist without this change: `test_model_map.py` (the 21 S0
  problems above) and `test_no_fund_names_in_sql.py` (fund names in `seeds/class_value_rule_signed.csv`, a file S1
  must not edit). The expected Windows line-ending failure of `test_class_text_rules.py` did not occur.
- CI fixture build (`ci/run_fixture_build.py --work <new folder>`): exit 0. Build `PASS=1730 WARN=6 ERROR=0
  TOTAL=1736` (`ci_fixture_expected_rates` passed, so the fixture gives no page date where none is expected); `run
  --empty` PASS=2; unit tests and drift `PASS=167 TOTAL=167`; second build `PASS=127 TOTAL=127`; every finding-id list
  identical across the two builds. The fixture has no maturity column, so the page read is not exercised there.

### Not run, and limits

- No full `dbt build`. Models outside the selection were not rebuilt or tested.
- The 79 published and 2,384 unpublished rows where production holds no date are not explained; they sit under their
  own `not_yet_explained` detail with a ceiling.
- The 60 positions corrections make are not read (section 6.1). The 3 Ares rows left under `printed_maturity_not_read`
  were not looked at one by one (the note predicted 3, `q_s1_still_empty.sql`).
- A count is a count. Equal to production is consistency, not correctness: both may read the same wrong cell. No page
  was read by a person. Whether "4/22/2125" is a misprint is not known.
