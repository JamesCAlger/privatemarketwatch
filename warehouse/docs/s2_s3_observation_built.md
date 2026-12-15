# Slice 6 S2 and S3: the observation tables and the warehouse's own mart

Built 2026-12-14 on `warehouse-slice-6`, not committed. Plan: `docs/2026-12-11-slice-6-plan.md` tasks S2 and S3. Spec:
`docs/2026-12-11-slices-6-7-spec.md` sections 2.1, 2.2, 2.8, 2.9. Basis for every count: `target/warehouse.duckdb` after the
selective build below.

## What was added

| File | What it is |
|---|---|
| `models/observation/int_observation_field.sql` | The long table: one row per published position and field |
| `models/observation/int_observation.sql` | The wide table: one row per published position, one column per field, plus `fields_unresolved` |
| `models/observation/_observation.yml` | Entries (kind `pipeline`), column tests, three unit tests |
| `models/marts_warehouse/wh_fact_observation.sql`, `_marts_warehouse.yml` | The warehouse's own mart (kind `marts`) |
| `macros/observation.sql` | The field list (`observation_fields`): field, source model, type. The one place a field is added |
| `seeds/observation_status.csv` (+ `_seeds.yml` entry) | The class of every status a source writes: has_value, absent, unresolved, withdrawn |
| `tests/int_observation_one_row_per_published_position.sql` | One row per published position in the wide table and the mart, none for any other row |
| `tests/int_observation_field_grid.sql` | Complete grid (position x field) in the long table; every field a column of the wide table and the mart |
| `tests/int_observation_field_sources_covered.sql` | No field, currency, FX rate or published footnote status of a source is dropped |
| `tests/int_observation_matches_field.sql` | The wide table equals the pivot of the long one; the mart's fair value equals the wide one's |
| `tests/int_observation_field_value_names_rule.sql` | Every value names a rule or a correction, except pinned counts (below) |
| `tests/observation_status_unique.sql` | One class per source and status in the seed |
| `scripts/slice6/q_s2_*.sql` | The five measurement queries below |

Changed:
- `dbt_project.yml`: the two new folders are tables; var `observation_value_without_rule_pin` (the pins, each with its reason).
- `pytests/test_text_models_no_production.py`: three tests for the new models (below).
- `ci/run_fixture_build.py` and `ci/README.md`: the CI fixture build selects `path:models/observation` and
  `path:models/marts_warehouse`.
- `docs/MODEL_MAP.md`: regenerated (235 models).

Not changed: `fact_observation` and every other mart, `macros/ledger.sql`, the seeds of signed rules, the wrappers, the
ledger decisions, every source model.

## The fields

31 fields. Each comes from one source model. "Status" lists the source's own vocabulary, with the class each status has
in `seeds/observation_status.csv`.

| Field | Source model | Type | Status (class) |
|---|---|---|---|
| fair_value, cost, principal_amount, principal_amount_usd, shares, pct_of_net_assets, interest_rate, interest_rate_cash, pik_rate, spread | `int_field_classed` (value); status, reason, rule, correction from `int_field_corrected` | number | normalised, corrected (has_value); absent (absent); unresolved (unresolved); withdrawn (withdrawn) |
| maturity_date | same | date | same |
| interest_rate_kind | `int_field_corrected.rate_kind` of the interest_rate row; `all_in` where a signed class rule set the rate | text | as interest_rate |
| principal_amount_currency, cost_currency | `int_field_corrected.currency` of the principal and cost rows | text | as that row |
| principal_fx_rate | `int_field_corrected.fx_rate` of the principal_amount_usd row | number | as that row |
| maturity_precision | `int_maturity_precision` (precision; reason = its `source`) | text | no status column; no_source_row (absent) where the position has no maturity date |
| issuer, instrument_text | `int_name_corrected` | text | read, corrected, no_page_row, page_row_after_corrections (has_value); withdrawn; no_source_row (absent) |
| asset_category, lien_position, instrument_type, asset_class, exposure_type, index_classification | `int_class_corrected` | text | no status column |
| industry_text, industry_filled | `int_industry_corrected` | text | read (has_value); not_industry, label_not_industry (absent); no_heading_at_level, no_rule, several_rules (unresolved) |
| gics_sector, gics_industry_group, gics_sub_industry | `int_industry_gics` (text_gics_*) | text | mapped (has_value); unmapped, several_rules (unresolved); no_industry (absent) |
| nonaccrual_status | `int_position_nonaccrual` (value and status = nonaccrual_status) | text | nonaccrual, accruing (has_value); unknown (unresolved) |
| non_qualifying | `int_position_status`, status_code non_qualifying | boolean | no status column; no_source_row (absent) where no footnote gives it |

A source with no status column: has_value where a value is present, else absent.

## What each column of `int_observation_field` means

| Column | Meaning |
|---|---|
| accession, context_id, cik, report_date | The published position (from `int_row_corrected` where `is_published`) |
| field | One of the 31 fields |
| value | The value as text, as the source holds it (a number or date cast to text; a flag 'true') |
| value_num, value_date | The number (numeric fields) and the date (maturity_date) |
| status | The source's own status; null where the source has none; `no_source_row` where the source has no row for the position |
| reason, rule_id, correction_id, grade | The source's; null where the source has no such column |
| source_model | The model the field is taken from |
| status_class | has_value, absent, unresolved or withdrawn (seed `observation_status`); added beside the brief's columns, see deviations |

`int_observation` has the key, one typed column per field, and `fields_unresolved` (a sorted list of the fields whose
status_class is unresolved; an empty list where none). `wh_fact_observation` renames the columns to `fact_observation`'s
names where the meaning is the same: `accession_number`, `src_context_id`, `cost_reported`, `shares_held`,
`pct_of_net_assets_reported`, `basis_spread`, `issuer_name_as_filed`, `instrument_description`, `industry_as_filed`,
`asset_category_as_read`, `lien_position_as_read`, `instrument_type_as_read`, `gics_sector_as_read`,
`gics_sub_industry_as_read`; the rest keep their field names. No `position_id`, no column from production.

## How the values are taken (what the union does and does not do)

- Amounts and rates: the value is `int_field_classed.value`. Where `int_field_classed.applied`: status `normalised`,
  reason `candidate_signed`, rule id the class rule key, correction id null. Today that is R2a (487 interest rates and
  487 cash legs at 0) and R2b (303 spreads). No applied row has a correction today (measured), so nulling the
  correction id hides nothing now.
- The rate kind of a signed R2a or R3 rate is `all_in`, as the header of `int_field_classed.sql` says a consumer must
  take it. 487 rows today.
- Names: the rule id is the rule of the published value: `rule_id_read` for status read or no_page_row; `page_rule_id`
  (or `label_rule_id`) for page_row_after_corrections, by the reason the source gives; null where a correction set the
  value. Grade is `value_grade`.
- Industry: `correction_id` is carried only where the correction states the value (outcome applied or reproduced);
  not where it is held for the owner (251) or absent. Reason is `not_industry_kind`.
- non_qualifying: rule id is the footnote rule ids, sorted, joined with ';'.
- Only the statuses that seed `footnote_status` marks `is_published` are carried (nonaccrual, through
  `int_position_nonaccrual`, and non_qualifying). restricted, pik, unfunded and issuer_commitment are not published and
  not carried.

## Measurements

All from `target/warehouse.duckdb` after the build below, run from `warehouse/` with `scripts/slice5/run_sql_db.py`.

**Positions per fund** (`q_s2_positions_per_fund.sql`). The wide table has exactly the published positions:

| CIK | Positions | Quarters | Published in `int_row_corrected` |
|---|---|---|---|
| 0001287750 | 21,201 | 17 | 21,201 |
| 0001803498 | 15,530 | 16 | 15,530 |
| 0001812554 | 10,527 | 15 | 10,527 |
| 0001837532 | 8,084 | 15 | 8,084 |
| 0001838126 | 8,442 | 14 | 8,442 |
| all | 63,784 | | 63,784 |

The long table: 63,784 x 31 = 1,977,304 rows.

**Rows per field and status** (`q_s2_field_status.sql`, 88 lines; the main ones):

| Field | Status | Rows | With value |
|---|---|---|---|
| fair_value | normalised / corrected | 63,738 / 46 | all |
| interest_rate | normalised / corrected / absent / unresolved / withdrawn | 35,289 / 44 / 27,027 / 1,409 / 15 | 35,333 |
| interest_rate_cash | normalised / corrected / absent / unresolved | 35,185 / 145 / 27,042 / 1,412 | 35,330 |
| spread | normalised / corrected / absent / unresolved / withdrawn | 48,347 / 112 / 13,186 / 2,125 / 14 | 48,459 |
| maturity_date | normalised / absent / unresolved | 53,387 / 10,390 / 7 | 53,387 |
| shares | normalised / corrected / absent / withdrawn | 8,762 / 209 / 54,798 / 15 | 8,224 |
| issuer | read / corrected / page_row_after_corrections | 63,695 / 29 / 60 | all |
| instrument_text | read / corrected / page_row_after_corrections / no_source_row | 41,853 / 36 / 56 / 21,839 | 41,945 |
| industry_text | read / not_industry / no_heading_at_level | 60,588 / 3,166 / 30 | 60,588 |
| gics_sector | mapped / no_industry | 62,978 / 806 | 62,978 |
| nonaccrual_status | accruing / nonaccrual / unknown | 62,897 / 886 / 1 | all |
| non_qualifying | (none) / no_source_row | 13,179 / 50,605 | 13,179 |
| maturity_precision | (none) / no_source_row | 53,387 / 10,397 | 53,387 |

The R2a and R2b rows moved from unresolved to normalised: interest_rate unresolved 1,896 in `int_field_corrected` to
1,409 here; cash leg 1,899 to 1,412; spread 2,428 to 2,125.

Things the counts show that are the source's, not this task's:
- 747 shares rows are `normalised` with no value (reason `moved_to_principal`).
- `interest_rate_kind` holds the text `unresolved` on 27,027 rows whose rate is absent.
- `industry_filled` holds a value on 2,380 rows whose status (the printed industry's) is `not_industry`: the fill comes
  from the same issuer elsewhere.
- `cost_currency` has a value on 1 row (set by a correction); `principal_fx_rate` on 3,539 rows (foreign principals).

**Positions with an unresolved field** (`q_s2_unresolved.sql`): 2,471 of 63,784. Per fund: 0001287750 1,216;
0001803498 3; 0001812554 775; 0001837532 308; 0001838126 169. Per field: spread 2,125; interest_rate_cash 1,412;
interest_rate 1,409; interest_rate_kind 1,409; industry_text and industry_filled 30 each; maturity_date 7;
nonaccrual_status, principal_amount_usd, principal_fx_rate 1 each.

**Values with neither rule nor correction** (`q_s2_no_rule.sql`). Every other value names one. These are pinned in
`dbt_project.yml` (`observation_value_without_rule_pin`), each with its reason:

| Source and field | Values | Why no rule |
|---|---|---|
| int_class_corrected, asset_category | 63,733 | The model has no rule column (the roll-up and class_text rules sit upstream) |
| int_class_corrected, asset_class | 63,435 | same |
| int_class_corrected, exposure_type | 63,766 | same |
| int_class_corrected, index_classification | 63,417 | same |
| int_class_corrected, instrument_type | 63,720 | same |
| int_class_corrected, lien_position | 63,780 | same |
| int_field_classed, interest_rate_kind | 28,426 | The kind `unresolved` on rate rows that are absent or unresolved |
| int_industry_corrected, industry_filled | 62,901 | The model has no rule column (the heading rule is `int_industry_read.rule_id`) |
| int_industry_corrected, industry_text | 60,511 | same |
| int_maturity_precision, maturity_precision | 53,387 | The model has no rule column |
| int_position_nonaccrual, nonaccrual_status | 63,784 | The model has no rule column |

**Fair value reconciliation** (`q_s2_fv_reconcile.sql`): per fund, the sum of `fair_value` in `wh_fact_observation`
equals the sum of the final fair value in `int_field_classed` over the published positions, difference 0.0 in all five
funds (0001287750 432,556,100,000; 0001803498 994,081,427,000; 0001812554 385,502,478,000; 0001837532 231,918,627,000;
0001838126 218,346,901,000). Both read the same chain: this shows the union and the pivot lose or add nothing, not that
a fair value is right.

## dbt and test runs

| Step | Result |
|---|---|
| `dbt parse` | no error |
| `dbt seed --select observation_status` | `PASS=1 WARN=0 ERROR=0 SKIP=0 TOTAL=1` |
| Build 1, `build --select "int_observation_field+" observation_status --exclude resource_type:unit_test` | `PASS=15 WARN=0 ERROR=2 SKIP=14 TOTAL=31`: the pin test before the pins were written (expected), and the grid test, which read the columns of the wide table before it was built (fixed: the test now names both tables with `depends_on`) |
| Build 2, same selection | `PASS=31 WARN=0 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=31` |
| Unit tests of the two models | `PASS=3 WARN=0 ERROR=0 SKIP=0 TOTAL=3`. A planted wrong expectation in two of them failed both (checked, then removed) |
| `scripts/model_map.py`, then `--check` | wrote 235 models, problems 0; current |
| `pytest pytests` | `1 failed, 744 passed` (742 before plus the three new tests; the failure is in "Stopped on") |
| CI fixture build | exit 0; see below |

## Stopped on

- **`test_nothing_reads_the_class_value_models_yet`** (`pytests/test_text_models_no_production.py`, from text slice C task
  C9) fails: it asserts that only `int_field_classed` reads the class value models, and `int_observation_field` now reads
  `int_field_classed`, as design decision 2 requires. The test was written for C9 ("no mart ... is switched to
  int_field_classed in this task"). It is NOT changed here (rule: an existing test that moves is reported, not edited).
  The owner's choice: let `int_observation_field` be a reader (the set becomes `{"int_field_classed",
  "int_observation_field"}`) or not. The header of `int_field_classed.sql` ("Nothing reads this model yet") is stale for
  the same reason and is not changed either.

## CI fixture build

`ci/run_fixture_build.py --work <new folder in the scratchpad>`: exit 0. Build `PASS=1764 WARN=6 ERROR=0 SKIP=0
TOTAL=1770` (S1: 1730 / 6 / 0 / 1736); `run --empty` PASS=2; unit tests and drift `PASS=170 TOTAL=170` (S1: 167); second
build `PASS=127 TOTAL=127`; every finding-id list identical across the two builds. The fixture's 30 published positions
give 30 rows in `int_observation` and `wh_fact_observation` and 930 in `int_observation_field`. The pin test is left out
there (tag `baseline_ceiling`); no fixture expectation file was added.

## What was not run

- No full `dbt build`. The ledger models were not rebuilt; no finding model or `ledger_finding_sources` entry was
  added or changed, so the 313 finding ids are not touched by this task. `q_s1_after_finding.sql` on the current
  database still gives 313 ids, md5 `c404bb5e5627bb49fd729bd04dcd0e44`; the ledger table was not rebuilt, so this is the
  S1 table read again, not a new ledger build.
- No comparison with production: no `cmp_` model and no comparison of `wh_fact_observation` with `fact_observation`.

## Deviations from the brief, and why

- **`status_class` column and seed `observation_status`.** The brief fixes the long table's columns and asks the yml
  to list which statuses count as has-a-value, absent, unresolved, withdrawn. `fields_unresolved` must list the
  unresolved fields of every source, and their statuses differ (`unresolved`, `unknown`, `unmapped`,
  `no_heading_at_level`...). So the list is a seed and the long table carries the class beside the status. A status
  not in the seed fails the build (not_null on `status_class`). The yml lists the classes too.
- **Status of a source with no status column.** `int_class_corrected`, `int_maturity_precision` and
  `int_position_status` have none; status stays null and the class is has_value where a value is present, else absent.
- **A signed class rule that empties a field** gets status `absent`, not `normalised` (as R1 would; none signed today).
- **`no_source_row`** is this model's own status for a grid cell the source has no row for. It is the only status the
  union writes.
- **`industry_no_heading_at_level`, `no_rule`, `several_rules` are classed unresolved**, not absent: the reader did not
  find the industry where the fund's rule points. 30 positions. An owner point (below).
- **Statuses carried:** only the published ones of `footnote_status` (nonaccrual, non_qualifying).
- **Currency and FX:** carried as three fields only (principal and cost currency, the dollar principal's FX rate), the
  ones a published row holds; a test fails if any other field gains one.
- **`interest_rate_kind`** has source model `int_field_classed`, because a signed rule sets it.
- **Test hook:** var `observation_fields_only` narrows the field list for unit tests. A pytest fails if
  `dbt_project.yml` sets it.
- **Pin test tagged `baseline_ceiling`** so the CI fixture build leaves it out: its counts are of the real data.

## Open points for the owner

1. The stopped test above: accept `int_observation_field` as a reader of `int_field_classed`.
2. Eleven source and field pairs name no rule (the table above). Most could name one if their source model carried
   the rule id it already has upstream (`int_industry_read.rule_id`, the class roll-up rule, the footnote rule ids
   behind `int_position_nonaccrual`). Adding those columns to the source models is not in this task.
3. The class of `no_heading_at_level` (unresolved here) and of `not_industry` with a filled industry.
4. The warehouse's own class fields (category, lien, instrument type, issuer kind, with rule and grade, in
   `int_class_position`) are not in the table: the spec names `int_class_corrected` (production's schema).
5. Whether the unpublished footnote statuses (restricted, unfunded, issuer_commitment, pik) should enter the table.

## Limits

- A count is a count. The fair value reconciliation shows the union and pivot add or lose nothing; it does not show a
  value is right. All of the values come from the same chain the comparison models already read.
- The class, industry and GICS values rest on rules and roll-ups graded mostly `untested`; nothing here grades them.
- The corrections in the source models are production's correction stores, loaded as readings; 67 of them find their
  row through production's holdings (the bridge). That route is the one accepted path to production, guarded by the new
  pytest; no production value is read.
- The tests on the grid and on the pivot check the shape. They cannot see a wrong value in a source.

## Rule ids carried through, 2026-12-14

Owner ruling 2026-12-14: carry the rule ids through, so that every value names the rule that gave it. Done for nine of the
eleven pinned pairs; two keep a pin (below). Basis for every count: `target/warehouse.duckdb` after the selective build
below. Not committed.

### Per pair

| Pair | Where the rule comes from | What was changed | Before | After |
|---|---|---|---|---|
| int_class_corrected, asset_category | `int_class_rollup_resolved.prod_<field>_rule_id` (the seed `class_rollup` rule that maps the read to the value) | `int_class_position`: six new columns `prod_<field>_rule_id` from the roll-up it already joins. `int_class_corrected`: new column `rule_id` = that rule where no correction states the value and the value is not null | 63,733 | 0 |
| int_class_corrected, asset_class | same | same | 63,435 | 0 |
| int_class_corrected, exposure_type | same | same | 63,766 | 0 |
| int_class_corrected, index_classification | same | same | 63,417 | 0 |
| int_class_corrected, instrument_type | same | same | 63,720 | 0 |
| int_class_corrected, lien_position | same | same | 63,780 | 0 |
| int_industry_corrected, industry_text | the industry_heading rule (`rule_id`) where `industry_source` is heading; the label-part rule (`label_rule_id`) where it is label | `int_industry_read_ungraded`: new column `industry_rule_id`, which reaches `int_industry_read` through its `r.*`; `int_industry_corrected`: new column `industry_rule_id` (null where an applied correction sets the value; none today) | 60,511 | 0 |
| int_industry_corrected, industry_filled | printed: as industry_text. Fill: the `industry_rule_id` of the issuer's printed positions in the filing the value is copied from, distinct, sorted, joined with ';' | `int_industry_read_ungraded` and `int_industry_corrected`: new column `industry_filled_rule_id` | 62,901 | 0 |
| int_maturity_precision, maturity_precision | the `int_field_corrected` maturity_date row the precision is decided from (page rule, `gd_maturity_date`, or its correction) | `int_maturity_precision`: new columns `rule_id`, `correction_id` | 53,387 | 0 |
| int_position_nonaccrual, nonaccrual_status | nonaccrual: `int_position_status.rule_ids` (footnote rules), sorted, joined with ';'. accruing: the named default `gd_nonaccrual_accruing` in the new seed `footnote_status_default` | `int_position_nonaccrual`: new column `rule_id`; new seed `footnote_status_default` (one row) | 63,784 | 1 (unknown) |
| int_field_classed, interest_rate_kind | none (below) | nothing | 28,426 | 28,426 |

`int_observation_field` reads the new columns and nothing else changed there: the class `rule_id`; `industry_rule_id` or
`industry_filled_rule_id` by field; maturity precision `rule_id` and `correction_id`; non-accrual `rule_id`. It stays a union.
Pins in `dbt_project.yml`: nine removed, `int_position_nonaccrual|nonaccrual_status` 63,784 to 1, `interest_rate_kind`
unchanged at 28,426; the reasons are rewritten. No pin was raised.

### Choices about defaults and lists

- **accruing gets a named default rule.** It is the model's inference (row read, every marker resolved, every linked
  footnote has a rule, none says non-accrual), not a statement of the filer. The project already names global defaults in
  a seed (`field_rule_default`, `gd_*`), so this default is named the same way: seed `footnote_status_default`, row
  `gd_nonaccrual_accruing`, with `relationships` to `footnote_status` and `unique`/`not_null` on the id. It was NOT added
  to `field_rule_default`: `int_field_rule` reads every row of that seed as an amount rule, and its `field` is a closed
  list. The SQL of `int_position_nonaccrual` still decides the value; the row only names it. The id is read by a scalar
  subquery, so a missing seed row leaves the rule null (caught by the new not_null test) and never drops rows.
- **unknown (1 position) and interest_rate_kind 'unresolved' (28,426) keep their pins.** Neither is a value given by a
  rule: 'unknown' says the footnotes could not all be read; 'unresolved' says no kind was read (on rows whose rate is
  absent, 27,027, or unresolved, 1,399). No rule id was invented for them. The honest representation is probably no
  value (value null, status class unchanged), but that changes the observation's values and the expectation of the
  existing unit test `int_observation_field_signed_class_rule` (p2's kind 'unresolved'). Stopped there; owner point 1.
- **A fill names the rules of the copied text**, not a rule of the fill step: the fill (owner answer 4) has no rule row.
  On today's data no fill copies from positions read by different rules (distinct rule texts = distinct single ids = 8).
- **Lists**: footnote rules and fill rules are distinct ids, sorted, joined with ';' (as `non_qualifying` already was).
- **Class rule = the roll-up rule**, the one that maps the read (category, lien, type, issuer kind) to the field. The
  read's own category rule (`category_rule_id`) is not carried. Where an issuer-kind correction changed the roll-up, the
  rule is the roll-up rule looked up with the corrected kind, and no correction id is named (as before: `int_class_corrected`
  names a correction only where it states the field).
- **Corrections win**: where a correction states the value (class; industry applied) the rule is null and the correction
  id names it, as for the amounts. Maturity precision carries both as its date row holds them.

### What did not move

Row count and `sum(hash(row))` over the existing columns are identical before and after for `int_class_position`,
`int_class_corrected`, `int_industry_read_ungraded`, `int_industry_read`, `int_industry_corrected`, `int_maturity_precision`,
`int_position_nonaccrual`, `int_observation_field` (all columns but `rule_id`) and `wh_fact_observation`. Column order: new
columns are last, except in `int_industry_read`, where they arrive through `r.*` before `grade`. The ledger: 313 ids, md5
`c404bb5e5627bb49fd729bd04dcd0e44` (`q_s1_after_finding.sql`), as before; `ledger_finding` was rebuilt in the build.

### Measurements after

- `q_s2_no_rule.sql`: two rows, `int_field_classed|interest_rate_kind` 28,426 (absent, unresolved) and
  `int_position_nonaccrual|nonaccrual_status` 1 (unknown). Was eleven rows.
- `q_s2_rule_by_field.sql` (new): per field, valued rows, with rule, with correction, share naming either, distinct rule
  ids (lists split) and distinct rule texts. Every field 100 pct except `interest_rate_kind` 55.434 pct (35,358 of 63,784)
  and `nonaccrual_status` 99.998 pct (63,783 of 63,784). Distinct rule ids: class fields 3 to 13, industry 8 each,
  maturity precision 2, non-accrual 9.
- `q_s2_field_status.sql`: 88 lines; only the with_rule column moved, on the class, industry, maturity precision and
  non-accrual lines (for example asset_category has_value 0 to 63,733; industry_filled not_industry 0 to 2,380;
  nonaccrual_status accruing 0 to 62,897). Every other number as before.
- `q_s2_positions_per_fund.sql` and `q_s2_fv_reconcile.sql`: identical to before (63,784 positions; FV difference 0.0 in
  all five funds).

### Tests

- New unit tests: `int_class_corrected_rule_id`, `int_industry_read_ungraded_rule_id`, `int_industry_corrected_rule_id`,
  `int_position_nonaccrual_rule_id` (the first unit test of that model), `int_observation_field_rule_carried`. Each has a
  false-positive case. A planted wrong expectation failed `int_observation_field_rule_carried` and
  `int_position_nonaccrual_rule_id` (checked, then removed).
- Existing unit tests whose given inputs gained the new columns, as nulls (no expectation changed):
  `int_class_position_issuer_kind_correction` (mock of `int_class_rollup_resolved`), `int_class_corrected_cases`,
  `int_industry_corrected_cases`, `int_observation_field_signed_class_rule`, `int_observation_field_no_source_row`.
- New data test: `int_position_nonaccrual.rule_id` not_null where the status is not unknown.

### dbt and test runs

| Step | Result |
|---|---|
| `dbt parse` | no error |
| Build 1, `build --select "footnote_status_default int_class_position+ int_industry_read_ungraded+ int_maturity_precision+ int_position_nonaccrual+" --exclude resource_type:unit_test` (28 models, including `fact_observation`, `fact_fund_period` and the ledger) | `PASS=253 WARN=6 ERROR=1 SKIP=15 TOTAL=275`: the pin test, before the pins were changed (expected) |
| Build 2, same selection, pins changed | `PASS=269 WARN=6 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=275`. The six warnings are the production-mart baselines on `fact_observation` (63, 210, 6, 116, 132, 6), the counts recorded in `docs/baseline_2026-11-18.md` |
| Unit tests of the changed models (13: eight existing, five new) | `PASS=13 WARN=0 ERROR=0 SKIP=0 TOTAL=13` |
| `scripts/model_map.py`, then `--check` | wrote 235 models, problems 0; current (one line changed: `int_position_nonaccrual` reads `footnote_status_default`) |
| `pytest pytests` | `745 passed` |
| CI fixture build (`ci/run_fixture_build.py --work <new scratchpad folder>`) | exit 0. Seeds `PASS=3`; build `PASS=1777 WARN=6 ERROR=0 SKIP=0 TOTAL=1783` (S2's record: 1764 / 6 / 0 / 1770; the 13 more nodes include the new seed, its column tests and the new not_null test, not itemised node by node); `run --empty` `PASS=2`; unit tests and drift `PASS=175 TOTAL=175` (S2: 170; five new); second build `PASS=127 TOTAL=127`; every finding-id list identical across the two builds |

### What was not run

- No full `dbt build`. The selection covers every model downstream of the changed ones (28 of 235).
- No comparison with production. `cmp_class`, `cmp_industry`, `cmp_nonaccrual` were rebuilt (downstream) but not read.
- `int_maturity_precision` has no unit test of its own; its new columns are a pass-through, checked by
  `int_observation_field_rule_carried` and the counts.

### Open points for the owner

1. interest_rate_kind 'unresolved' (28,426) and nonaccrual_status 'unknown' (1): make them no value (null) in the
   observation tables? That changes `wh_fact_observation` values and one existing unit test expectation. Production
   stores 'unresolved' as a kind, so the mart would then differ from production's shape there.
2. Whether the class fields should also name the read's category rule (`category_rule_id`) beside the roll-up rule.
3. Whether a named default rule in a seed (`gd_nonaccrual_accruing`) is the representation the owner wants for accruing.

### Limits

- A rule id says which rule gave a value, not that the value is right. The class roll-up and industry rules are graded
  mostly `untested`.
- The accruing default is an inference from absence; naming it does not make it a statement of the filer.
- A fill's rule ids name the rules of another position's printed text; that the issuer match (case-folded name) is right
  is not tested here.

## Placeholders are not values, 2026-12-14 (owner ruling)

- `int_observation_field` now holds no value where the rate kind is the text `unresolved` or the non-accrual status
  is `unknown`. The status column still carries `unresolved` / `unknown`, so the row is still counted as unresolved.
- Both remaining pins went to 0 and were removed (`observation_value_without_rule_pin: {}`). Every value in the table
  names a rule or a correction (`scripts/slice6/q_s2_no_rule.sql`: 0 rows).
- Why they arise (`scripts/slice6/q_s2_placeholders.sql`): the rate kind says how the all-in rate was read, so it is
  `unresolved` wherever there is no all-in rate (no fact 26,975, nil 52, unresolved 1,409, withdrawn 15). The one
  `unknown` non-accrual status is a position with a footnote marker the reader could not resolve.
- Owner: `accruing` stays the value where no footnote says non-accrual (named default rule `gd_nonaccrual_accruing`);
  the class fields name the roll-up rule only.
- Different from production on purpose: production stores the word `unresolved` as the rate kind.
- Build of `int_observation_field+` with unit tests: `PASS=28 WARN=0 ERROR=0 TOTAL=28`. `pytests`: 745 passed. No full
  build; the CI fixture was not re-run after this change.
