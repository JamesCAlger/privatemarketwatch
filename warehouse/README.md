# warehouse

A dbt project that turns the pipeline's outputs into position-level marts for the five v0.5 funds.
It reads `data/output/`, the filed layer and the readings (below), and writes nothing outside
`warehouse/`. It builds into `warehouse/target/warehouse.duckdb`, which is not tracked.

## Run

    .\warehouse\dbt.ps1 build            # build every model and run every test
    .\warehouse\dbt.ps1 build --select staging
    .\warehouse\dbt.ps1 show --inline "select * from {{ ref('dim_fund') }}"

Do not run it while a batch build or rebuild is running.

## Words dbt uses

- **Source**: a file or table dbt reads but does not build. Ours are the pipeline's Parquet and CSV files, declared in `models/staging/_sources.yml`.
- **Model**: one SQL `select` in one `.sql` file. dbt turns it into a view or a table and works out the build order from the `ref()` and `source()` calls inside it.
- **Staging model** (`stg_`): a thin view over one source. It renames, types and filters. It holds no business rule. Later steps swap what a staging model reads without touching the marts.
- **Mart**: a table meant to be queried: a fact table (`fact_`, the measurements) or a dimension (`dim_`, the things being measured).
- **Seed**: a small CSV kept in the project and loaded as a table. Ours are in `seeds/` (for example `manager_brand.csv`, `concept_map.csv`, `reading_action.csv`).
- **Test**: a query that must return no rows. Generic tests (`unique`, `not_null`, `relationships`) are declared in the `.yml` files; hand-written ones are the `.sql` files in `tests/`.
- **Baseline test** (`tests/baseline_*.sql`): measures a condition that is true of today's data and should not be. It warns while its count is above zero and fails the build if the count rises above its ceiling in `dbt_project.yml` (`baseline_max`). A count may fall. Raising a ceiling is a deliberate edit.
  Since slice 6 S7 (2026-12-15) no baseline test warns: each that did is either PINNED (macro `pin_config`: it fails when the count differs from the recorded number in either direction; dated reason in var `pin_reason`), deleted because a ledger finding covers its rows, or turned into a ledger finding (var `s7_removed_tests`). Table: `docs/s7_test_treatment.csv`; account: `docs/s7_s8_built.md`; guard: `pytests/test_s7_test_treatment.py`.
- **Partial parsing**: dbt can reuse a cached parse and leave tests out of a run. It is switched off in `dbt_project.yml` so that no test is silently left out.

## Environment

`warehouse\.venv` holds dbt. Recreate it with:

    python -m venv warehouse\.venv
    warehouse\.venv\Scripts\python.exe -m pip install -r warehouse\requirements.txt

Never install dbt into the machine's shared `python`.

## The filed layer (a second source)

A **source** is data dbt reads but does not build. Besides the pipeline's `data/output/` files, there is now
a second one: `warehouse/data/filed/`. A separate parser (`warehouse/filed_parser/`) reads each cached SEC
filing once and writes Parquet tables describing what was filed, nothing interpreted. Spec:
`docs/filed_layer.md`. dbt reads those files as source `filed` (staging views `stg_filed_*`).

Run the parser first, then dbt:

    .\warehouse\parse.ps1            # skips filings already parsed; --reparse after a parser change
    .\warehouse\dbt.ps1 build

What the new tests measure (`tests/filed_*.sql` must return nothing; `tests/baseline_filed_*.sql` warn):

- Structure: keys are unique, every link (fact to context, placement to table row, footnote to fact) points at something that exists, placements agree with their facts on concept and context, and every filing folder has one manifest whose row counts equal the table rows (a missing or empty table file fails).
- Bridge to the old pipeline: does each published holdings row's filing and context exist in the filed layer, does its fair value equal the filed fair-value fact, and how many position facts sit in no table row. Measured counts and their causes are in `docs/baseline_filed_2026-11-18.md`.

A passing build means the tables are internally consistent and their row counts tie to the manifests. The bridge tests measure where the filed layer differs from the old extractor (2,009 published rows have no fair-value fact on their context, 896 position facts sit in no table row, 2 values differ). Neither shows the data is right: passing tests do not mean the data is correct.

## Readings (a third source)

How each filer is read, and the fixes made to single rows, as two tables. A loader
(`warehouse/readings_loader/`) copies them from the new pipeline's wrappers (`warehouse/wrappers/<cik>.json`) and
the warehouse's own corrections (`warehouse/corrections/`) into `warehouse/data/readings/`. dbt reads them as source
`readings` (staging views `stg_reading_rule`, `stg_correction`, `stg_reading_not_loaded`, `stg_wrapper_drift`,
`stg_correction_store_drift`). Spec: `docs/intermediate_spine.md`. Since slice 7 (loader version 20) the corrections
are the warehouse's own: one file per fund, `warehouse/corrections/<cik>.csv`, and `_rules.csv` for the row-removing
rules (`readings_loader/corrections_store.py`), copied once from production's two row stores and two agent stores by
`scripts/corrections_copy.py copy` with no value changed (4126 corrections and 13 rules; `correction_id` is a hash of
every other column, so equal ids prove an equal copy). From then on they are edited here. `scripts/corrections_copy.py
check` reports what production changed since the copy and takes nothing over. The files are byte-exact (`-text` in
`.gitattributes`). Value entries are `stg_correction` kinds `value` (keyed by a production `row_id` for the agent
ones) and `add_row`; the rules are rows of `stg_correction_rule`, which no model applies. Seed `correction_field` maps each
correction field, by store, to this layer's field and the step it acts at. Inventory:
`docs/baseline_corrections_2026-11-24.md` section 1.

**Where fund rules are edited.** Owner decision 2026-11-19: the new pipeline keeps its own copy of each v0.5
fund's wrapper in `warehouse/wrappers/`, taken byte for byte from production's `data/overrides/bdc_xbrl_wrappers/`
(hashes in `warehouse/wrappers/_source.json`). From now on the new pipeline's fund rules are edited there: the
old-style `source_encodings` declarations, and the new-style top-level `reading_rules` list (objects with
`target`, `action`, `parameter`, selectors `concept_namespace` (a glob on the filer's own domain) with
`concept_local`, `accession`, `axis`, `member`, `label`, `feature`, optional `valid_from` / `valid_to`, and
`evidence`). Production keeps reading its own wrappers until cutover. A change made to a production wrapper is
not seen here and must be carried into the copy by hand. dbt hashes the wrapper files at build time
(`stg_wrapper_drift`, paths from the vars `wrappers_dir` and `production_wrappers_dir`; since slice 4
the hash is of the text with CRLF line endings read as LF, so line endings alone are not a change):
`baseline_production_wrapper_changed` (ceiling 0) fails the build until the copy is brought up to date and
`_source.json` updated, and `baseline_wrapper_copy_changed_since_load` (ceiling 0) fails it when a copy was
edited after the last load (run `load_readings.ps1` again). The corrections store is checked the same way
(`stg_correction_store_drift`, var `corrections_dir`): every file of a scope fund, and `_rules.csv`, is text-hashed;
`baseline_correction_store_changed_since_load` (ceiling 0) fails the build on a file edited, added or removed after
the last load.

**Standard concepts.** The XBRL concepts every filer uses (fair value, cost, principal, shares, share of net
assets, rate, spread, PIK rate, maturity, ownership percent) are defined once, in `seeds/concept_map.csv`: local
name plus namespace pattern, never the prefix. Models read the seed; `pytests/test_no_concept_literals.py` fails
if a SQL file writes one of those names. A filer's own concept is a fund rule in its wrapper copy.

    .\warehouse\load_readings.ps1    # rewrites the folder; same inputs give the same manifest
    .\warehouse\dbt.ps1 build

- A **rule** says how a filer's tag or label is read (for example: the rate tag holds the all-in rate). It
  carries forward every quarter.
- A **correction** fixes one field on one row of one filing. It does not carry forward.
- `seeds/reading_action.csv` is the closed list of actions a rule may name. A rule naming anything else
  fails the build.
- The loader stops on a wrapper key or entry it does not understand. Nothing is skipped silently.

Nothing in this layer is applied to data yet. A passing build shows the stores were copied faithfully,
not that any rule or fix is right. Counts: `docs/baseline_readings_2026-11-19.md`.

## Where a model sits and what it is (the model map)

`docs/MODEL_MAP.md` lists every model: its folder, its kind, one line on what it is, what it reads, what reads it, and
the programs outside dbt that read it. It is generated; do not edit it.

- Intermediate models sit in a folder under `models/intermediate/`: `read`, `page`, `names`, `rates_text`, `class`,
  `industry`, `footnotes`, `totals`, `corrections` (the models published data is built from), `findings` (finding models
  and the rows behind them), `checks` (models that exist to be tested), `agent` (worklists, bundles, proposals) and
  `compare` (`cmp_*`, against production). A model's schema entry sits in a `.yml` in the same folder.
- Every intermediate model states its kind in its `.yml` entry (`config: meta: kind:`), and any model read by a program
  under `scripts/`, `ci/`, `ledger/`, `readings_loader/` or `filed_parser/` lists those programs
  (`config: meta: outside_readers:`).
- After adding, moving or renaming a model, or writing a script that reads one: edit the `.yml` entry, then run
  `.venv\Scripts\python.exe scripts\model_map.py` from `warehouse/`. `pytests/test_model_map.py` fails until the map is
  current, and also when a model has no description or kind, when the kind does not fit the folder, or when a model that
  published data is built from reads a check, agent or comparison model.
- Models are found by name everywhere (dbt, the ledger's stored finding ids, several pytests): moving a file is safe,
  renaming a model is not.
- The CI fixture build selects `path:models/intermediate/*/int_*.sql`: an intermediate model one folder down, named
  `int_*`. A model placed deeper, or directly in `models/intermediate/`, is not built there (and the pytest above refuses
  the second).

## The intermediate layer (row roles)

The models in `models/intermediate/` read the filed layer and the readings and decide, for every context of
every parsed filing of the five funds, what the row is. They are tables (`int_*`), built after the staging
views. Spec: `docs/intermediate_spine.md` (section 6.2). Counts: `docs/baseline_roles_2026-11-19.md`.

- A **context** is one filed row of facts: a date and the members that say what it is about (for a
  position, the investment identifier, which carries the label).
- A **selected filing** is the one filing that speaks for a fund and quarter (`int_filing_selected`). When
  a quarter has an original and an amendment, the amendment wins if it is full; a cover-only amendment is
  skipped. A quarter it cannot decide (two originals, a partial amendment) is refused, with the reason.
- A **role** is what a context is. Rules are tried in order and the first that fires decides
  (`int_source_row`, with the rule number and a reason on every row):

| Role | Meaning |
|---|---|
| position | A holding: one loan, equity line or fund interest. Published unless it sits in a JV's own schedule, or is cash (published, flagged `is_cash`). |
| aggregate | A total, subtotal, heading or the cash bucket: by its label, because its fair value equals the rows below it, or (rule 10) a fair value the filer tagged with no identifier on class, industry, affiliation or issuer axes only. |
| comparative | A prior-period figure in the same filing. |
| not_schedule | Not a schedule row (no investment identifier and not a rule 10 total, or no fair value). |
| superseded | In a filing that was not selected for its quarter. |
| unresolved | The rules disagree, or a row reads as a position but carries no term (no principal, shares, rate, spread, PIK rate or maturity) and no rule says it is one. Never published; counted by a baseline test. |

- **Rule 10, a filer's tagged totals (totals slice T1).** A context with no investment identifier (rule 1) is
  `aggregate` by rule 10, not `not_schedule`, when it carries the investment fair value (seed `concept_map`) at the
  filing's period end and every dimension on it is on an axis of `seeds/aggregate_axis.csv` of kind class, industry,
  affiliation or issuer; a context with no dimension (the fund total) when the seed has the kind `none` row. The seed
  also lists the axes kept out on purpose (kind `excluded`: fair-value hierarchy, valuation, the fund's own debt, JV and
  entity axes, with the reason). Rule 10 is decided in rule 1's place; the cross-check does not apply to it (a context
  with no identifier never becomes a position). It changes no published row. Counts:
  `docs/baseline_totals_2026-11-30.md`, section "T1".
- A **general rule** applies to every fund. Text patterns and axes live in `seeds/role_pattern.csv`
  (for example: a label segment starting with "total" is an aggregate).
- A **fund rule** applies to one fund and lives in that fund's wrapper copy, `warehouse/wrappers/<cik>.json`
  (old-style `source_encodings`, new-style `reading_rules`). A fund rule wins over a general one.
  `seeds/reading_action.csv` lists the actions a rule may name.
- **The comparison with production** (`cmp_row_set`): this layer's position rows against production's
  holdings, joined on filing and context. Every row on one side only gets a cause (for example
  `convention`: cash this layer keeps and production drops). Each cause has a ceiling in `dbt_project.yml`.
  Quarters production has not been built with are left out and listed (`cmp_excluded_quarter`).
  Agreement shows the two pipelines agree. It does not show either is right.

**Label split rules (text slice L task L2).** A fund rule of action `label_split` says how that fund's identifier
labels are cut into issuer, instrument and other parts in one format between two dates (`valid_from` required). The
pattern is matched in full and its named groups are the parts; the rule lists must-match and must-not-match labels. They
are written by `scripts/text/label_split_rules_to_wrappers.py` and applied by a later task. Seed `label_split_default`
(the whole label is the issuer) applies only where no fund rule covers a label's date. Counts and what this cannot show:
`docs/baseline_text_label_2026-11-27.md` section 2.

After editing a wrapper copy:

    .\warehouse\load_readings.ps1    # the copy into warehouse\data\readings
    .\warehouse\dbt.ps1 build        # roles, comparison and every test

A new fund rule needs `evidence` (the loader stops without it), and a `label_pattern` needs at least one
`label_examples_no_match` (the build fails without it); every listed example is tested against the pattern. A row moving between roles shows in the comparison
counts and the unresolved count, and fails the build if a ceiling is passed.

## Amounts: reading and converting a field (slice 3)

For every position row, five amounts are read from the tagged facts: fair value, cost, principal (and
its currency), shares, and share of net assets. A sixth, the principal in US dollars, is worked out
from the principal. Spec: `docs/intermediate_spine.md` sections 5 and 6.3 to 6.4. Counts and the
comparison with production: `docs/baseline_amounts_2026-11-22.md`.

Three models, one decision each, built in this order (dbt works the order out from `ref()`):

| Model | What it decides | One row per |
|---|---|---|
| `int_field_read` | Which filed fact is the field's value, unchanged: the number as tagged, its unit, the printed text | position row and field (five) |
| `int_field_rule` | Which rule converts the field | position row and field (six) |
| `int_field_normalised` | The value after that rule's action, with the filed value beside it | position row and field (six) |

**Reading uses a seed.** `seeds/concept_map.csv` says which standard XBRL concept holds each field
(local name and namespace pattern). A seed is a small CSV that dbt loads as a table, so changing it is
a data edit, not a code edit. A filer that uses its own concept gets a fund rule in its wrapper copy
(`concept_is_fair_value`, `concept_is_cost`). Two different numbers for one field on one row make the
field `unresolved`; nothing is picked.

**Each value names the rule that decided it.** Rules come from two places, and both are rows:

- global defaults, the seed `seeds/field_rule_default.csv` (priority 10). Example: a fair value tagged
  in US dollars is taken as filed (`as_filed`); a share of net assets tagged as a fraction is turned
  into a percent (`fraction_to_percent`);
- fund rules in the wrapper copies (priority 20, or 30 when they name a filing or a row feature).
  Example: `principal_usd_reference` makes a foreign principal's dollar value `to_usd` at the report
  date's currency rate. `seeds/action_field.csv` says which fields each action acts on, and on which rows.

**Rule resolution** (`int_field_rule`): every rule that matches the row is a candidate. The highest
priority wins. At equal priority a rule that names a filing beats one that names only a row feature.
Two rules still equal are an error: the field is left empty with reason `rule_conflict`, and a
ceiling-0 test fails the build. A rule that needs a row feature the row lacks makes the field
`feature_missing`, never "no match". The action must be in `seeds/reading_action.csv` and built for
that field, or the field is `action_not_built`.

**Currency rates** come from `data/reference/monetary_conversion/fred_h10_usd_per_unit.csv` (var
`fx_rate_file`, view `stg_fx_rate`), the file behind production's rates. A quote more than 7 days
before the report date is not used: the dollar principal stays empty (`no_fx_rate`). The file was
refreshed on 2026-11-23 and now ends 2026-11-13.

**The comparison with production** (`cmp_amount`): this layer's amounts against production's, on the
rows both sides have (`cmp_row_set`), joined on filing and context. Fair value, cost and principal must
agree to the dollar (owner decision D1). Every difference gets a cause from a closed list, set by a rule
on row features, and each cause count has a ceiling per field in `dbt_project.yml` (`cmp_amount_max`).
Agreement shows the two pipelines agree. It does not show either is right: a value both read wrongly
in the same way counts as equal.

Every field that is empty for a reason is counted by a baseline test with a ceiling (for example 130
dollar principals with no currency rate). A passing build means the counts did not grow, not that the
values are correct.

## Rates: reading and converting a rate (slice 4)

For every position row, the same three models also read the rate tags, the PIK rate, the spread and
the maturity date, and convert them. Counts and the comparison with production:
`docs/baseline_rates_2026-11-23.md`. Open questions for the owner:
`docs/owner_review_rate_readings_2026-11-23.md`.

**Three stored rates** (production's contract, kept here):

| Field | What it is |
|---|---|
| `interest_rate` | The all-in rate, in percent: what the loan pays in total, cash and PIK together |
| `interest_rate_cash` | The cash leg: the part paid in cash |
| `pik_rate` | The PIK leg: the part paid in kind (added to the loan, not paid in cash) |

Beside them: `spread` (the margin over the reference rate, in percent), `maturity_date`, and
`rate_kind` on the `interest_rate` row (`all_in`, `cash` or `unresolved`: how the rate tag was read).
Where all three rates are set, a test checks that cash plus PIK equals all-in.

**How a tag becomes a rate.** Filers tag rates as fractions (0.095 for 9.5%). The default rule turns a
fraction into a percent (`fraction_to_percent`, times 100). Which leg the filer's rate tag holds is a
fund rule in its wrapper copy: `rate_is_all_in` (the tag is the all-in rate; cash = all-in less PIK) or
`rate_is_cash_leg` (the tag is the cash leg). Under `rate_is_all_in`, a row with no PIK rate read gets
cash = all-in (owner ruling, 2026-11-23; reason `cash_equals_all_in`). Production leaves that cash leg
empty. The risk: if a loan pays some PIK but the filer did not tag it, the cash leg is too high.
Where the page itself says so, the cash leg is not stored: if the rate's own printed cell contains
the word PIK on its own (for example "6.00% PIK" or "11.62% (4.50% PIK)"; not "Pikes" or "SPIKE"),
the cash leg is unresolved, reason `pik_printed_not_tagged` (controller ruling, 2026-11-23; model
`int_rate_tag_cell`). A rule is a row of data, not code: the global defaults are
rows of `seeds/field_rule_default.csv`, and `seeds/action_field.csv` says which fields and rows each
fund-rule action acts on.

**Unresolved** means the layer could not decide the value from what it reads, so the field is empty
and the reason says why. Each reason has a ceiling (a baseline test). The main ones:

| Reason | Meaning |
|---|---|
| `scale_not_decided` | A rate tagged above 1 in a ratio unit (for example 7.0): it may already be a percent. The layer does not guess from the size of the number. A fund scale rule can settle it (below) |
| `text_not_read` | The rule needs printed text the warehouse does not read yet: the printed total margin, or (for a row with only a PIK tag) the printed rate type and the loan class. `action_field.unread_input` names the missing input |
| `values_differ` | Two different numbers filed for one field on one row |
| `unit_not_pure` | A rate in a unit that is not a ratio |

**Scale rules (owner ruling, 2026-11-23).** Some filers tag a rate as a percent (13.00) where the
standard is a fraction (0.13). The layer does not decide this from the size of the number. Instead
the fund's wrapper copy holds a dated rule per filing and field: action `ratio_value_is_percent`,
with the filing's accession, the field and how the page prints it (`percent`, or `basis_points` for
a spread printed as "S+450"). The rule carries its evidence and author. It applies row by row, only
where that row's printed number agrees (model `int_rate_scale`). A row whose print disagrees stays
`scale_not_decided`. Three tests keep this honest: every decided row is re-checked against the
printed page, a rule that decides no row fails, and no stored rate may rest on an undecided number.

What the print check proves, and what it does not. In inline XBRL the tagged number is computed from
the displayed text, so "the printed number equals the tag" is close to automatic. The parts that
tell a percent from a fraction are the percent sign after the number, and the reference rate plus
"+" before a basis-point margin. The evidence test catches a logic error in `int_rate_scale` and a
filing that stops fitting its rule. It cannot catch a wrong rule (a rule on the wrong field, or a
page that prints a wrong rate). Every number above 1 in the ruled filings agreed, so today the
row-by-row gate only protects against future filings or changes. A rate tag that holds a margin
("S+610" tagged as the interest rate) is a wrong-field problem, not a scale problem: it gets no scale
rule.

**A missing rate is not "no rate".** Empty means this layer could not read a rate, not that the
position pays none. For example a row with only a PIK tag has a printed coupon, but its all-in rate is
empty until the printed text is read. One fund (Blue Owl) tags no interest rate at all.

**The comparison with production** (`cmp_rate`): the same rows and join as `cmp_amount`. Rates agree
within 1e-9 percentage points. Every difference gets a cause, and each cause (and each detail of
`needs_store_not_loaded`) has a ceiling. Agreement shows the two pipelines agree. It does not show
either is right: a rate both read wrongly in the same way counts as equal, and a rate missing on both
sides counts as `both_empty`.

A passing build means the counts did not grow and the checks hold. It is not a statement that the data
is correct.

CI runs a build on an invented fund, without the repository's data: `ci/README.md`.

## Corrections: applying them to amounts and to the row set (slice 5 Task 3)

The readings loader loads production's corrections (`stg_correction`). Slice 5 applies them on top of the
normalised values, never in place: each corrected value sits beside the filed and the normalised value,
and names the correction that set it. Spec: `docs/intermediate_spine.md` section 6.5. Counts:
`docs/baseline_corrections_2026-11-24.md` section 2.

| Model | What it decides | One row per |
|---|---|---|
| `int_correction_target` | Which row each correction acts on (a context id, or identifier text in the same filing) | correction and target |
| `int_correction_fair_value_cell` | What the printed fair-value cell shows, for a fair value a correction supplies on a row with no fair-value fact | such row |
| `int_correction_screen` | The outcomes that need no value (deferred field, refused key, wrong type, conflict, printed cell) | correction and target |
| `int_row_corrected` | The position set after corrections: every position, plus rows a correction makes positions | position row |
| `int_field_reread` | The conversion chain run again on those rows, before and after the corrections at step `filed` | run, row and field |
| `int_correction_application` | The outcome of each correction: applied, no_op, rejected, failed, deferred, with a reason | correction and target |
| `int_field_corrected` | The corrected value of every field, beside the filed and normalised values | position row and field (eleven) |
| `int_rate_adjacent` | Which position takes the rate facts of its neighbouring rate-only context (Ares rule, owner decision 5) | taker row |
| `int_rate_corrected_input` | The rate reading's inputs on each position a rate correction acts on, before and after the corrections | run and position row |
| `int_rate_corrected` | The rate reading on those inputs, what each correction changes, and why a corrected row fails | run, row and rate field |

**The macros behind the chain.** The bodies of `int_field_read`, `int_field_rule`, `int_amount_normalised`,
`int_rate_scale`, `int_rate_tag_cell` and `int_rate_normalised` live in macros of the same names (a macro is
a reusable piece of SQL with inputs). Each model calls its macro on its usual inputs; `int_field_reread`
calls the same macros on the few rows corrections touch, so both runs follow one set of rules.

**Rates are corrected by running the rate reading again (slice 5 Task 4).** A corrected rate, cash leg, PIK
rate or rate kind replaces an input of the rate reading, and `int_rate_corrected` runs the reading again on the
corrected inputs, so the cash leg and the kind follow from them (as in production, where the corrections come
before the step that derives the legs). A corrected kind decides the reading on its row and becomes the row's
rule. A spread or maturity correction replaces the published value. A corrected row whose legs do not add, or
whose corrected value no rule can read, is `failed` and nothing is stored. `int_rate_adjacent` builds the Ares
rule that gives a position the rate facts filed on its neighbouring rate-only context.

**The production bridge was a debt, and is paid (slice 7 Task 3).** 69 corrections found their row through
production's holdings file. They now carry their own filing and context id (list: `docs/slice7_rekeyed_corrections.csv`),
and no correction reads production to find its row. One exception: a Blue Owl correction whose text matched rows of
two contexts in production stays keyed by text, finds no position, and is rejected `target_not_found`. A new correction
must name a filing and a context id or identifier text (the store refuses a row id).

Agreement with production is not correctness: applying production's corrections makes the two
pipelines agree; no check here sees a wrong correction.

## Corrections: what is applied and what is recorded (slice 5)

**Where corrections come from.** Production fixes some values by hand. The fixes sit in "correction
stores": two CSV files of row corrections, entries in the fund wrappers (untagged values, relabels), and
two agent stores (positions an agent adds, one rate fix). The readings loader copies them into one table,
read by the staging view `stg_correction` (a view is a saved query; dbt rebuilds it on every build). Each
row says: in this filing, on this row (a context id, an identifier text or a production row id), set this
field to this value. The list of stores is in `docs/baseline_corrections_2026-11-24.md` section 1.

**Five outcomes.** Every correction gets exactly one outcome on each row it acts on, in the model
`int_correction_application`, with a reason:

| Outcome | Meaning | Example reason |
|---|---|---|
| `applied` | The value was used | (none) |
| `no_op` | Nothing to change: the row already holds the value, or the correction is a note | `equal_to_normalised` |
| `rejected` | It cannot be applied as written | `target_not_found`: no such row |
| `failed` | It was tried and could not be executed | `no_fx_rate`: a foreign amount with no exchange rate |
| `deferred` | It sets a field this layer does not hold yet (coupon and reference-rate text, maturity precision, the agent position metadata; names since task L8, classes since task C10 and the industry since task I6 are held) | `field_not_held` |

Nothing is dropped. A test fails the build if a loaded correction has no outcome, and each outcome and
reason has a ceiling (the build fails if its count grows).

**Industry corrections are a test set, held for the owner (text slice I task I6).** An industry correction
(`extracted_industry`) is compared with the industry the page prints above the position (`int_correction_industry`,
by page key: case, "(continued)" and spacing are not differences). One that agrees is `no_op`
`reproduced_by_read`. One that differs, or that names an industry where the fund's rule reads the heading as not an
industry, is `no_op` `held_for_owner`: by owner answer 5 it is listed with both values
(`docs/i6_industry_corrections.csv`, written by `scripts/text/i6_export_list.py`) and applied to nothing until the owner
reads the list. `int_industry_corrected` carries the industry after corrections (equal to the read today) with the
correction beside it; releasing a correction later is a change of its outcome, not a rewrite.

**A correction never erases a filed value.** The corrected value is a new column beside the old ones.
`int_field_corrected` holds, for each field, the filed value, the converted value before corrections
(`value_normalised`) and the corrected value, and names the `correction_id` that set it. So you can always
see what the filing said, what the rules made of it, and what the correction changed. If a correction is
later found wrong, removing it from the store and reloading (`load_readings.ps1`) brings the earlier
value back on the next build.

**Agreement, not proof.** These are production's own corrections. Applying them makes this layer agree
with production, and the comparison models (`cmp_amount`, `cmp_rate`, `cmp_row_set`) then show far fewer
differences. That is agreement between two pipelines. It does not check any correction against the
filing: a wrong correction is applied the same way on both sides and shows as equal. A passing build is
not a statement that the data is correct.

## Page structure (text slice P)

The filed layer stores each printed table row and its cells. These models say where things sit on the
schedule page, so later slices can read printed text by column and heading. They read the filed layer only
and decide no field value. Counts and judgement calls: `docs/baseline_page_structure_2026-11-26.md`.

| Model | Decides |
|---|---|
| `int_page_position` | The printed row of each position's fair-value fact (`one_row`, `several_rows`, `not_placed`) |
| `int_page_table` | Which printed tables are schedule tables (they hold a position row), their width, their header line(s) |
| `int_page_cell` | The true column of every non-empty cell: colspans summed, a rowspan from the row above resolved |
| `int_page_column` | The column units under each header (two-line headers give "interest/cash"), with a signature |
| `int_page_schedule` | Which page tables form one schedule (the fund's, a joint venture's, unfunded commitments) |
| `int_page_cell_column` | Which column each data cell is in, by which rule (a currency marker joins the number after it; no column on a row laid out unlike the table), and the cell's shape |
| `int_page_column_filing` | Per filing, table header and column: tables, cells by shape, tagged facts by concept (the unit later bundled) |
| `int_page_heading` | Heading rows: no facts, one non-empty cell, below the header; the run of headings each sits in and its depth from the bottom. No meaning assigned. Since totals T4 also a label row whose facts are all aggregate or nil, above a position (`heading_with_facts`); a page-top repeat is a continuation only while its section is open |
| `int_page_heading_total` | (totals T4) The printed total rows the heading model reads, before corrections (`int_page_total_row`'s aggregate rows, same macro `page_total_row_core`) |
| `int_page_heading_close` | (totals T4) Which headings each total row closes: the heading its label names, every level for a fund total, or the level its innermost kind's member names in the schedule; else none (`close_unmatched`) |
| `int_position_heading` | For each level 0 to 3, the nearest heading above each position in its schedule, dropped when a higher section heading or (T4) a total row that closes its level lies between |

A schedule printed over many pages is many tables, each with its own header. Baseline tests count
positions with no printed row, rows whose width is not the table's, tables with no header, and tables
where one tagged field's facts sit under two columns. Nothing here says a value is correct, and no page
was read by a person.

## Names: issuer and instrument (text slice L)

These models read the issuer name and the instrument text of each position from two places: the printed
page (it leads) and the identifier label of the filing's XBRL (it is the check). They change no number.
No spine, staging, `cmp_` or mart model reads them. Every value carries a rule id and a grade (`checked`,
`matches_few_rows`, `untested`, `owner`). Agreement of page and label, and agreement with production, is
consistency, not correctness: no page was read by a person. Counts and decisions:
`docs/baseline_text_label_2026-11-27.md`. State and open questions: `docs/HANDOFF.md`, last section.

What differs per fund is a rule row in the fund's wrapper copy (`wrappers/<cik>.json`, `reading_rules`),
loaded by `readings_loader/` (loader version 13 at the end of slice L; 14 since text slice C task C3; 15 since totals task T5, kind `block_layout`). No model holds a CIK or a fund name. Rule kinds:

- `label_split`: how a label is cut into parts in one format between two dates. The parameter holds a
  pattern with named groups, or a `cut` (cut the issuer at a separator where the tail holds an instrument
  word), or a `head_cut` (cut the head at the printed headings). `label_marker` names a phrase to cut out.
- `label_source`: where one table signature prints the issuer and the instrument (a column, a carry from
  the row above, or a cut of the issuer cell at " - ").

| Model | Grain | What it decides |
|---|---|---|
| `int_label` | one row per labelled context | The label as filed and as corrected (a relabel), the affiliation segment, the trailing row number (held when the page prints it as part of the name), the marker |
| `int_label_read` | one row per labelled context | Which `label_split` rule reads the label, on what core text; the head cut |
| `int_label_part` | one row per context, part, level | The parts: issuer, instrument_text, heading_text, rate_text, maturity_text, row_number, affiliation_marker, marker |
| `int_label_outcome` | one row per labelled context | `split`, `issuer_only` or `unparsed` (and why) |
| `int_page_name_rule` | one row per `label_source` rule | The rule as typed columns |
| `int_page_name_cell` | one row per published position | The printed issuer and instrument: own cell, carried cell, cut, refused cut with its held tail |
| `int_text_name_read` | one row per context, part, level | The published value (page first), its source, rule and grade; agree, differ, page_only, label_only |
| `int_text_name_held` | one row per context and constraint | The label value or the failed text, held beside the field |
| `int_text_name_withheld` | one row per context | The label's instrument where the page rule has no instrument column: never published |
| `int_text_name_finding` | one row per finding id | One finding per fund, constraint and rule pair; the id is a function of the rules |
| `int_text_name_agreement` | one row per fund, quarter, part | Share of positions where page and label agree (reported, not gated) |
| `int_text_name_constraint`, `int_text_name_word` | one row per context and constraint; one per published text | Constraints N1 to N10 and the word flags they use |
| `int_text_name_unit_member`, `_unit_label`, `_worklist`, `_bundle` | per label, per unit | The residue: labels no rule reads, grouped into units, with the bundle an agent is given |
| `int_text_name_proposal_*` | per run and unit | Proposed rules and the checks on them; a measurement the owner reads, nothing is published |
| `int_correction_name`, `int_name_corrected` | per correction target; per position and field | Name corrections decided against the read; the corrected text beside the read text. `int_name_corrected` is the ONE published basis for names (after corrections): a position a correction made published with no printed row has status `no_page_row` (or `corrected`) and `has_page_row` false |
| `int_name_corrected_page_cell` | per position a correction made published that the read has no row for | (L11 part B) Its printed row, placed after corrections from the facts of its own context (all in one row), and the page read of that row by macro `page_name_read`, the one definition `int_page_name_cell` also calls. Feeds `int_name_corrected` (status `page_row_after_corrections`, `page_row_found_by`) |
| `int_name_corrected_constraint`, `_finding`, `_listing` | per published position and check; per finding id; per unit | The checks only the corrected basis can see: N2 on every published position, the whole-label issuers of positions with no printed row (a finding, and a listing in the worklist's form), and page against label (N4 and N5 `_corrected`) on a row found after corrections |
| `cmp_name` | per context and field | This layer against production, one cause per difference (not built in CI, like `cmp_rate`) |

How to run the residue chain (from the repository root; the run folder is `text_runs/<run id>/`):

1. `.\warehouse\dbt.ps1 build --select int_text_name_bundle+` to build the worklist, the bundle and the checks.
2. `warehouse\.venv\Scripts\python.exe warehouse\scripts\text\export_bundles.py <run folder>\bundles 100 --kind name`
   writes the bundles.
3. `propose_rules.py <run folder>\bundles <run folder> <env file> --kind name --model <model>` sends one
   request per bundle (a paid call; `--dry-run` sends nothing). Run it only with the owner's go.
4. `proposals_to_seeds.py <run folder> warehouse\seeds --kind name`.
5. `.\warehouse\dbt.ps1 build --threads 2 --select "text_name_proposed_rule+ text_name_proposed_case+"`, then
   `evaluate_proposals.py <run folder> --kind name`. It writes `verdicts.tsv`, the owner's list.
6. `accepted_rules_to_wrappers.py --kind name --run-dir <run folder>` (`--freeze --units <key>`, then `--check`,
   then the write; header of the script) writes a rule into a wrapper only for a unit the owner names. Then
   `.\warehouse\load_readings.ps1` and a full build. The 2026-11-28 run accepted none.

Kind `class` (text slice C task C7, owner go for the paid run 2026-11-30, ceiling 5 USD) uses the same chain with its own scripts and no
dbt model: `export_class_bundles.py`, `propose_rules.py --kind class`, `evaluate_proposals.py --kind class`. It is a check on the class
vocabulary and sets no value; see the paragraph "The class reader" in section Class. Every kind of `propose_rules.py` now has a cost stop
(`--max-usd`, default 4.50).

Kind `block` (totals slice T9, owner go of 2026-11-30: hard stop 20 USD, aim about 10 USD) is the block-remediation agent. It reads ONE
block whose printed total does not equal the sum of its members and proposes a probable cause, the printed rows it relies on and a kind of
fix (`scripts/text/block_proposal_contract.py`: causes `row_missing_from_data`, `row_counted_twice`, `value_wrong_scale`,
`value_wrong_other`, `row_in_wrong_block`, `printed_total_wrong`, `rounding`, `cannot_tell`; fix kinds `extractor`, `layout_rule`,
`correction`, `disposition_as_filed`, `check_repair`, `none`). It changes no data. Steps, from the repository root, run folder
`warehouse/text_runs/2026-11-30_block_run1/`:
1. `warehouse\.venv\Scripts\python.exe warehouse\scripts\totals\export_block_bundles.py <run folder>` (read-only on the warehouse) writes
   `bundles/seeded/` (each not_tied block of each resolved T7 seeded case, built from the seeded membership and values) and `bundles/real/`
   (each `block_not_tied` finding of `int_block_finding`), and `manifest.tsv` outside `bundles/` (unit key to the finding or case, and the
   expected answer of a seeded unit; never sent). A bundle holds the block's numbers, the computed hints, whether a layout rule was needed
   (yes or no) and the printed rows of the span plus 5 above and below; no fund name, CIK, accession, context id, production value, expected
   answer or case kind (pytest `test_block_agent.py`). A span of more than 60 rows keeps 15 full rows at each end and the rows a hint names;
   the rows between are compact (no cells).
2. `propose_rules.py <run folder>\bundles\seeded <run folder> <env file> --kind block`, then the same with `bundles\real`. Both write to
   the run folder: `proposals/<unit key>_<order>.json` and one `usage.csv`, so the cost stop (default `--max-usd` 20 for this kind) counts
   both sets. Model `claude-sonnet-5-5`, reply limit 2000 tokens, two orders per unit, system prompt cached, resume as kind class.
   `--dry-run` sends nothing and needs neither key nor package. The paid run needs the owner's go.
3. `evaluate_proposals.py <run folder> --kind block` (or `evaluate_block_proposals.py`) writes `evaluation.txt` (seeded: cause accuracy,
   row pointer accuracy, repeat agreement, confident and wrong; real: repeat agreement, causes and fix kinds, every proposal most dollars
   first) and `block_proposals.tsv`. Agreement with seeded answers measures the agent on errors we planted, not on real ones.
4. `warehouse\.venv\Scripts\python.exe warehouse\scripts\totals\record_block_proposals.py <run folder> [--dry-run]` records the real
   proposals where fwd and rev agree as ledger `proposal` decisions through the record script's validation. It fixes `by` to
   `agent:<run folder name>` itself (no `--by` option) and refuses any other kind. Run it only after the owner has seen the evaluation.
   Since 2026-12-01 it refuses a line whose difference is not the finding's difference in the last build, and HOLDS every agreed
   line whose bundle compacted a member row, whatever its cause (ruling 24, widened by review 2): dry run on the T9 run, 45 to
   record, 19 held, 0 refused. Said before (2026-12-01, first fix wave): only `rounding` lines held, 54 to record, 10 held.
   Owner decision 2026-12-01: proposals are recorded only after the ledger has a finding history; nothing is recorded yet.
   Counts and the dry-run estimate: baseline section "T9 part 1".
   The reply parser refuses an object that repeats a key ("duplicate key"). `scripts/text/reparse_block_raw.py <run folder>
   --check` re-parses the saved raw replies and reports whether each outcome is the saved one; it writes and renames nothing.

The hard constraints N1 to N3 have one test each, ceiling 0 (`int_text_name_constraint_n1`, `int_name_corrected_n2`,
`int_text_name_constraint_n3`). Since text slice C task C1 (owner, 2026-11-28) each is an error and blocks the build; before that they warned. The residue worklist is `int_text_name_worklist` together with
`int_name_corrected_listing` (the read may not see corrections, so the units only the corrected basis sees are listed there).

The CI fixture exercises the label models, the page models, the read, the held, withheld and finding
models, the constraints and the name corrections (`ci/README.md`; `tests/ci_fixture_expected_names.sql`).
It does not build `cmp_name`, and it has no rate rule, so rate finding ids are not tested across builds.

## Class: category, lien, instrument type (text slice C)

Text slice C (2026-11-29 to 2026-11-30; closed by task C12). Slice C reads the class of each position from what the filing
prints: four fields, then maps them to production's six class fields. It changes no amount or rate (task C9 lists the class-dependent
changes and applies none until the owner signs). State, rulings and open questions: `docs/HANDOFF.md`, section "State after text slice
C". Counts: `docs/baseline_text_class_2026-11-29.md` (final section "Final counts of slice C"). Agreement between two printed sources,
with the label, with production or with a correction is consistency, not correctness. No page was read by a person.

**How little of the published class is tested (read this before any agreement figure).** 98.4 pct of published categories, every published
lien and 98.0 pct of published types rest on ONE printed source: the heading alone (BCRED, HPS), the cell alone (Ares, Apollo), or a cell's
child under a generic heading (`refined`, nearly all Blue Owl: agreement at the family level only, the child rests on the cell). Graded
`checked` (two page sources state the same value): 955 categories (1.5 pct), 327 types, no lien; two page sources disagree on 38 categories
and 135 types (`scripts/text/q_cf_6_one_source_share.sql`, 2026-11-30; per fund in the baseline's final section). For all five funds almost
every published class rests on one printed source; for Ares and Apollo there is no second page source on any position.
(Owner rulings of 2026-11-30: categories on one source 97.7 pct, agree 1,417, graded checked 1,360; the rise is 462 Blue Owl positions whose
"revolving / delayed draw debt commitments" heading is now read as loan, like their cells. Baseline, last section.)

**Structure to know (final fix wave, ruling 48).** Through `int_correction_class` and `int_correction_application`, the class read
(`int_class_read_basis`, which calls the read macro) sits upstream of the corrected amounts and names (`int_field_corrected`,
`int_name_corrected`) and of `cmp_amount` and `cmp_rate`. Values are not affected: those models take no class step. But in `dbt build` a
failing error test on a model skips everything downstream of it, so the two class tests on that path,
`baseline_int_correction_class_outcomes` and `int_class_read_basis_not_a_correction_target`, are warnings (ceilings unchanged): a new class
correction in a production store lists itself without stopping the amounts layer. The other error tests of the class read stay errors; the
fix report lists which models each can skip.

No model holds a CIK or a fund name. Class values live in the seeds, except the cash-flag value (`cash`, macro `class_text_read`) and the two
issuer kinds (`company`, `fund_vehicle`) and `fund_interest` written in the roll-up and position models; these are global, not per fund.

**The fields and their value lists.** Each field takes only the values of a global seed, the same for every fund (a wrapper rule may
use only these values; tests `class_text_rule_values`, `int_text_class_values_in_list`):

| Field | Seed | Values |
|---|---|---|
| `category` | `seeds/class_category.csv` | loan, debt_security, debt_unspecified, structured_debt, structured_equity, structured_unspecified, preferred_equity, common_equity, equity_unspecified, warrant, fund_interest, derivative, cash, other |
| `lien` | `seeds/class_lien.csv` | first_lien, first_lien_last_out, unitranche, second_lien, other_secured, secured_unspecified, unsecured, subordinated |
| `instrument_type` | `seeds/class_type.csv` | term_loan, delayed_draw, revolver, bond_or_note, certificate, clo_tranche, shares, units, lp_or_llc_interest, warrant, other |
| `issuer_kind` | (no seed) | fund_vehicle where a printed text names a fund, joint venture or vehicle as the issuer; empty otherwise (company is the default, applied only at the roll-up) |

Each value has a plain definition and one printed example in its seed. `class_category.takes_lien` marks the categories that may carry
a lien (the debt family only); `parent` marks the three unspecified categories as parents; `family` (debt, structured, equity, fund,
derivative, cash, other) is what the constraints and the C9 rules read. Unitranche and first lien last out keep the printed value; only
the roll-up folds them into First Lien. Empty means "the page does not state it", never a guess.

- `seeds/class_category.csv`, `class_lien.csv`, `class_type.csv`: the only values the three fields may take, the same
  for every fund, each with a plain definition and one printed example. `takes_lien` marks the debt categories.
  `fund_vehicle_category` (2026-11-30, ruling 56) names the category the read publishes on a page-stated fund vehicle (fund_interest on
  the three ownership categories of the equity family, and on debt_security since ruling 57).
- `seeds/class_rollup.csv`: from (category, lien, instrument_type, issuer kind) to production's `asset_category`,
  `lien_position`, `instrument_type`, `asset_class`, `exposure_type`, `index_classification`. Keys `*` (any) and
  `(empty)` (no value); target status `value` or `undecided` (production decides from words in a fund's name).
- `seeds/class_prod_value.csv`: production's measured value set per field; every roll-up target must be in it.
- `seeds/cmp_class_cause_value.csv` (task C11): the value lists the cause tests of `cmp_class` read (the structured family, the liens and
  equity categories with no production counterpart, the fund-vehicle issuer kind, production's preferred, loan, real-estate, fund and no-signal
  values).
- `int_class_rollup_resolved`: one row per combination of the lists and issuer kind, with the six targets and
  `rollup_status` (`complete`, `undecided`, `incomplete`). Later tasks read only this model.
- `int_class_rollup` (one row per rule, with specificity) and macros `class_rollup_match` (best rule per combination
  and field) and `class_rollup_combinations` (every combination of the lists, with the allowed rule).

- `class_category.parent` (controller ruling 8): the three unspecified categories are parents (debt_unspecified of loan and
  debt_security; equity_unspecified of common_equity, preferred_equity, warrant; structured_unspecified of structured_debt and
  structured_equity). Where a heading gives the parent and the cell a child, task C4 publishes the child and counts agreement.
  Test `class_category_parent_in_list`.

Owner sheet: `docs/c2_value_lists.md`. Counts: `docs/baseline_text_class_2026-11-29.md` section C2.

**The vocabulary (task C3).** Every distinct printed instrument text, and every heading text that holds a class word, is
mapped once per fund to the three fields: a rule of kind `class_text` in the fund's wrapper copy (loader version 14). The
mapping is edited in ONE file, `scripts/text/class_vocabulary.csv` (cik, source, text key, printed text, category, lien,
instrument_type, issuer_kind, under_category, states_no_class, dates, unsure_other, note); `scripts/text/class_rules_to_wrappers.py` writes
it into the wrappers (`--check` writes nothing), then `load_readings.ps1` and a build. Match is exact on the key: the published
instrument text case-folded (macro `class_text_key_instrument`), or the heading key (macro `class_text_key_heading`, the page
models' `page_heading_key`). A new spelling is a new text and shows as unmapped. A rule may be conditional on the category the
heading gives (`under_category`; macro `class_text_rule_fires`); outside its condition the text states nothing. A rule may also
carry `issuer_kind = fund_vehicle` (fix round 1, controller ruling 11): the text names a fund, joint venture or vehicle as the
issuer, apart from the instrument's category (an industry heading "Investment Funds and Vehicles" states it with no category);
company is never stated, it is the default. A lien always needs a category (ruling 10).

| Model | Grain | What it holds |
|---|---|---|
| `int_class_text_rule` | one row per rule | The rules as typed columns |
| `int_class_text_coverage` | per fund, source, text key | Positions, rules, unmapped, conflict, dead rules, status |
| `int_class_text_screen` | per fund, heading key | Headings with a screen word (seed `class_screen_word`) and no rule: a listing, never a value |
| `int_class_text_conditional_unfired` | per published position | Positions whose instrument text has only conditional rules and none fires under the heading categories above (test `class_text_conditional_unfired`, warn above 0) |

Tests (per-fund ceilings in `dbt_project.yml`, measured 0): `class_text_unmapped_fund_ceiling`, `class_text_dead_rule`,
`class_text_screen_fund_ceiling`; error at 0: `class_text_rule_overlap`, `class_text_rule_values`,
`class_text_rule_key_matches_printed`, `class_text_rule_fires_cases`; unit tests `int_class_text_coverage_cases`,
`int_class_text_screen_cases`. Owner sheet: `docs/c3_class_vocabulary.csv` and `.md`. Counts: baseline section C3. A mapping row
is a judgement from the printed text; agreement with production is consistency, not correctness. (Task C12: the column tests on
`int_class_text_rule` were removed as duplicates of `class_text_rule_values`.)

How to change a mapping (one text, one fund), from the repository root:

1. Edit the row in `warehouse/scripts/text/class_vocabulary.csv` (empty field = not stated; `unsure_other` non-empty puts the line on
   the owner's unsure list). Do not edit the wrapper copies by hand: they are hash-bound.
2. `warehouse\.venv\Scripts\python.exe warehouse\scripts\text\class_rules_to_wrappers.py --check` (from `warehouse/`: shows which
   wrappers would change), then the same without `--check` (writes them, LF bytes, sorted).
3. `.\warehouse\load_readings.ps1` (reloads the readings; the wrapper drift test fails until this is done).
4. `.\warehouse\dbt.ps1 build --threads 2` (a full build; 4 threads run out of memory). A changed mapping changes the rule's id and its
   finding key (ruling 20), so finding ids that use it change once. Regenerate the owner sheet with `scripts/text/q_c3_6_owner_sheet.sql`
   through `scripts/text/l8_export_list.py` (header of the query).

**The read (task C4, controller rulings 15 to 22).** One definition, macro `class_text_read` (`macros/class_text_read.sql`), reads
each published position from four sources apart: the cell (the page instrument text through the fund's instrument_text rules; a
conditional rule is tested against the nearest category heading's category), the nearest heading that states each field (fields one
by one), the label's instrument part and the row's cash flag (category cash where no page text gives one). Category and lien: the
heading leads; a heading parent with a cell child publishes the child (`refined`); outside one family the heading's value is
published and the cell's held (`differ`). Type: the cell leads. Issuer kind: fund_vehicle where any page source says so; the default
company is applied only at the roll-up. A lien is published only on a category that takes one. Fix round 1: a farther heading whose
category conflicts with the nearest category heading is a superseded section (the heading model keeps an earlier section above the one
that replaced it) and gives no field; it is listed (`superseded_section_heading`), not held as a conflict (ruling 18). Where no page
source states a field, the label's value is published (`label_only`, untested) unless the label contradicts the page on category
(ruling 16; blocked values are held, `label_contradicts_page`). A label equal to the cell that lost a differ is not held again (ruling
19). Grade `checked` only where cell and heading state the same value; `refined`, `one_source` and `label_only` are untested. A rule's
finding key includes its mapped values (ruling 20, macro `class_text_rule_key`).

**The fund-vehicle step (owner ruling of 2026-11-30, HANDOFF ruling 56).** The owner: "economically JVs and fund interests are the same,
i.e. there is part ownership of the underlying assets of the entity". So an ownership interest in a joint venture or fund vehicle is
`fund_interest` in every fund. In the read: where a PAGE source (the cell or a non-superseded heading; not the label, not a correction)
states the issuer kind fund_vehicle and the decided category has a value in seed column `class_category.fund_vehicle_category`
(equity_unspecified, common_equity, preferred_equity), that value (`fund_interest`) is published. Status, source and rule stay those of the
reading that gave the ownership category; `fund_vehicle_step_from` (on `int_text_class_read`, and `category_fund_vehicle_step_from` on
`int_class_position`) keeps that category; the grade is `untested` even where heading and cell agree, because no page source states
fund_interest itself. The label's category is compared through the same step. Ruling 57 (owner, 2026-11-30: "fund interest, for
consistency"): `debt_security` is stepped too, so a bond, note or certificate of a fund vehicle (the 24 Ares subordinated certificates and
notes) is fund_interest; its printed lien is held (`lien_without_debt`, fund_interest takes no lien) and its type stays. A loan or
`debt_unspecified` of a fund vehicle keeps its category (the controller's boundary: fund finance is a real loan; none exists today), and so
do a warrant and a structured tranche. Look-through (tagging a fund interest by its underlying holdings) is deferred by the owner. Not modelled: the owner's
"control differences" (a joint venture against a passive fund interest); the printed heading text stays on the row. Held values are not
changed: a joint venture section over an equity cell is still held as `cell_differs_from_heading`. Test
`class_category_fund_vehicle_category_valid`; unit cases p22 to p25 of `int_text_class_read_cases`.

**Owner rulings of 2026-11-30 on the vocabulary (HANDOFF rulings 53 to 55).** A revolver or delayed draw is category `loan` even where the
words do not say loan (ruling 53; the delayed-draw part was the controller's extension of the owner's answer on revolvers, confirmed by the owner 2026-11-30). "(DD)" is
delayed draw (ruling 54). "Vehicle Units" names a fund vehicle (ruling 55, the owner's "I believe so"; no mapping change). Ruling 12
("<lien> Secured Debt - <form>" without loan is debt_unspecified) now holds only for forms that are neither revolver nor delayed draw.

| Model | Grain | What it holds |
|---|---|---|
| `int_text_class_source` | per position, source, field stated | What the cell, the nearest heading and the label state, with rule and heading distance |
| `int_text_class_read` | per position and field | Value, source, grade, rule, status (agree, refined, differ, one_source, label_only, no_value, not_compared), the other source, the label check, held values |
| `int_text_class_held` | per held value | cell_differs_from_heading, heading_conflict, superseded_section_heading, lien_without_debt, label_differs, label_contradicts_page, cash_text_differs |
| `int_text_class_finding` | per fund, constraint, rule pair | Stable id (md5 of fund, constraint and the two rule keys), positions, example |
| `int_text_class_agreement` | per fund, quarter, field | Status counts, coverage, share agree, label check |
| `int_text_class_freshness` | per fund, quarter, kind, field, key text | Task C5: where the printed page and the label drift apart between a fund's consecutive quarters (four kinds: page class or text changed under the same label, label class or text changed under the same printed issuer and instrument). Keyed on text, not on a position; value sets compared on a letters-and-digits form for text (fix round 1); kind 1 only where the label states the class; text rows carry `difference_kind` (`prefix_only`, `other`); `key_is_unique` marks the clean rows. A listing: it changes no value and does not say which side is stale |
| `int_text_class_constraint` | per published position and constraint | Task C8: the constraints K1 to K10 between the class and the numbers on the row (a debt position carries debt terms, an equity position no principal or floating terms, a warrant, fund interest and cash no debt terms; three information constraints list preferred with a rate, structured equity with terms, and debt with no lien). The table of constraints is seed `class_constraint`; the families are `class_category.family`. result pass, fail, not_applicable; reason. Flags only: nothing changes a value or blocks a build. Reads the class read, so a constraint is as good as the class |
| `int_text_class_constraint_finding` | per fund, constraint, category rule | Stable id (md5 of fund, constraint and the category rule key), positions, example; the owner list is `docs/c8_class_constraint_failures.csv` |
| `int_class_corrected_page` | per position and field | The same read after corrections: positions a correction made published (`corrected_page`: cell, label, cash flag; no heading) and positions whose instrument text a correction changed (`corrected_text`: the corrected cell with the read's headings) |
| `int_class_corrected_heading_rule` | per position | Positions read without headings whose filing has class-stating heading rules (test warns above 0, ruling 22) |
| `int_class_position_read` | per position published after corrections | Task C10 (it was `int_class_position`): the class as the READ gives it, no class correction: the four fields, `read_by` (read, corrected_page, corrected_text), `issuer_kind_from` (page, label, default), production's six fields from `int_class_rollup_resolved`, `rollup_status` |
| `int_class_read_basis` | per position published after corrections | Task C10: the read each class correction is tested against, rolled up. The same read without any name correction (a cycle otherwise, see below); per-field roll-up status (`value`, `undecided`, `no_rule`) |
| `int_correction_class` | per class correction target | Task C10: the seven class fields (`asset_category`, `instrument_type`, `lien_position`, `issuer_category`, `index_classification`, `asset_class`, `exposure_type`; seed `correction_field` step `class`) tested against the ROLLED-UP value of the read in production's schema, then decided: `no_op reproduced_by_read`, `no_op already_absent`, `applied` (reason `rollup_undecided`, `read_has_no_value`, `class_basis_label_only`, `class_basis_unsure_rule`, or none), `no_op target_not_published`, `failed value_not_known`. `int_correction_application` takes its outcomes from here (no class field is `deferred` any more) |
| `int_class_position` | per position published after corrections | `int_class_position_read` plus the one class correction that changes more than its own field: an applied `issuer_category` correction sets the issuer kind (`issuer_kind_from` = `correction`, seed `class_issuer_category` maps CORPORATE to company and FUND to fund_vehicle) and the roll-up is looked up again |
| `int_class_corrected` | per published position and production-schema class field | Task C10: the class after corrections (six fields): `value`, `value_read`, `correction_id`, `correction_outcome` (applied, reproduced, absent), `reason`, `differs_from_read`. Later tasks read this for the published production-schema class. Nothing reads it yet |
| `int_class_value_candidate` | per published position, field and candidate change | Task C9: the published numbers that depend on the class, as candidates (R1a to R1d no principal on equity or fund, R2a and R2b the withheld PIK-only reading on debt, R3a and R3b a PIK dividend as an all-in rate, R4 no principal on structured equity; each with a twin `<key>_unsure_basis` for positions whose class rests on an unsure vocabulary line or the label, signed apart). Rules are seed `class_value_rule`; `value_before` (corrected) and `value_after`; `class_basis` page, label_only, unsure_rule. Owner lists `docs/c9_*.csv`, sign-off page `docs/c9_owner_sign_off.md` |
| `cmp_class` | per published position and production-schema class field | Task C11: this layer's class after corrections against production's (`fact_observation`), one cause per difference; not built in CI |
| `int_field_classed` | per row of `int_field_corrected` | Task C9: the corrected value with a candidate applied ONLY where its rule key is in seed `class_value_rule_signed`. The seed is empty (2026-11-29): nothing is applied, `value` equals the corrected value everywhere (two error tests). Nothing reads it yet; `cmp_amount`, `cmp_rate` and `cmp_row_set` would have to read it once a rule is signed |

The read models have no path to production or to the corrections; `int_class_corrected_page`, `int_class_corrected_heading_rule`,
`int_class_position`, `int_class_value_candidate` and `int_field_classed` sit on the corrected side (pytest `test_text_models_no_production.py`; no `int_text_` model is on the corrected
side). Lineage of the class corrections (task C10): `int_class_corrected_page` reads `int_name_corrected`, which reads `int_correction_application`,
which now reads `int_correction_class`; so `int_correction_class` cannot read `int_class_position_read` (a cycle) and reads `int_class_read_basis`
instead. The basis differs from the read of record on 32 positions read from a corrected instrument text (24 in the read's own fields, 8 after the
roll-up); test `int_class_read_basis_not_a_correction_target` (error, 0) fails if a class correction targets one. `class_basis` of a correction says
what the read's value rested on (page, label_only, unsure_rule, default: reproduced BY THE DEFAULT, not by a reading). A correction on a position that
is not published is `no_op target_not_published` (slice 5 applies numeric corrections there; the class is read for published positions only). Notes:
`docs/c10_class_corrections.md`. `int_class_position` reads `int_class_position_read` and `int_correction_class`; `int_class_corrected` reads those three. The read models
have no path to any of them (pytest). A class correction is compared with the ROLLED-UP value of the read, never with the read's own field;
"reproduced" is consistency between this layer and a correction production already applied, not evidence the correction is right, and nothing is
retired. Ceilings: `class_correction_outcome_max`, `class_issuer_kind_applied_max` (C10). Owner lists `docs/c10_reproduced_class_corrections.csv` (225 rows) and `docs/c10_applied_class_corrections.csv`
(1 applied, 6 not published). Tests and ceilings: baseline section C4; vars `class_no_category_max`, `class_held_max`, `class_no_value_max`,
`class_rollup_incomplete_max`, `class_freshness_max` (C5), `class_constraint_fail_max` (C8), `class_value_candidate_max` (C9). To apply a
C9 rule: add its key to `seeds/class_value_rule_signed.csv` only on the owner's word, with the HANDOFF line. Owner lists `docs/c4_class_differ.csv`, `c4_class_heading_conflicts.csv`,
`c4_class_label_differs.csv`, `c4_class_superseded_sections.csv`, `c5_class_freshness.csv` (unique-key rows only), `c8_class_constraint_failures.csv`. Agreement is consistency between texts the same filer typed.

Against production (task C11): `cmp_class`, one row per published position and production-schema class field, compares `int_class_corrected` with
production's fields in `fact_observation` (production's row: `cmp_row_set` side both, published basis, outside `cmp_excluded_quarter`; a position
with none is `not_in_production`, counted, not compared). Every differ, empty_here and empty_in_production row has one cause from a closed list of
20, each a stated test on columns, in a fixed order (model header); `tests_matched` shows overlaps. Value lists come from seed
`cmp_class_cause_value` (test `cmp_class_cause_value_valid`) and `class_category.family`; no class word is written in the model. `page_sources_agree_production_differs` (named `old_wrong` until the final fix wave) means exactly
that: two printed sources agree and production differs; it does not say which side is right. Ceilings per fund, field and cause: var `cmp_class_max` (tests
`baseline_cmp_class_above` error, `_moved` warn); `not_yet_explained` rows listed in `docs/c11_not_yet_explained.csv`, its rows in
`docs/c11_page_sources_agree_production_differs.csv` (was `c11_old_wrong.csv`). Nothing reads `cmp_class` (pytest `test_cmp_class.py`); it is not built in CI, its unit test runs there. Counts and the
cause-to-owner-choice map: baseline section C11. Agreement with production is consistency, not correctness.

**Statuses of a read field** (`int_text_class_read.status`, and `category_status`, `lien_status`, `instrument_type_status` on
`int_class_position`):

| Status | Meaning | Grade |
|---|---|---|
| `agree` | cell and heading state the same value | checked |
| `refined` | the heading states a parent (for example debt_unspecified) and the cell a child (loan); the child is published. Agreement at the family level only | untested |
| `differ` | cell and heading state values outside one family; the leading source's value is published (heading for category and lien, cell for type) and the other is held | untested |
| `one_source` | one page source states the field (most positions: Ares and Apollo print class in the cell only, BCRED and HPS mostly in a heading only) | untested |
| `label_only` | no page source states it; the label's value is published because it does not contradict the page's category (ruling 16) | untested |
| `no_value` | nothing states it (for example the type of a heading-only position) | - |
| `not_compared` | lien only: the category takes no lien, or there is no category | - |

`checked` means only that two texts the same filer typed agree. Held values (`int_text_class_held.constraint_name`):
`cell_differs_from_heading`, `heading_conflict`, `superseded_section_heading` (page layout: an earlier section heading kept above the one
that replaced it; it gives no field), `lien_without_debt`, `label_differs`, `label_contradicts_page`, `cash_text_differs`. One finding per
fund, constraint and rule pair (`int_text_class_finding`).

**Which side each model is on** (pytest `pytests/test_text_models_no_production.py`, list `FORBIDDEN` and the `int_text_` prefix; the
label-side pytest `test_label_side_reads_the_page_only_where_a_ruling_allows` is slice L's):
- Read side (no path to production, to `cmp_` models or to the correction step): every `int_text_class_*` model (`_source`, `_read`,
  `_held`, `_finding`, `_agreement`, `_freshness`, `_constraint`, `_constraint_finding`), and the vocabulary models `int_class_text_rule`,
  `int_class_text_coverage`, `int_class_text_screen`, `int_class_text_conditional_unfired`. `int_class_rollup` and
  `int_class_rollup_resolved` read seeds only.
- Corrected side (after the correction step; read models may not read them): `int_class_corrected_page`,
  `int_class_corrected_heading_rule`, `int_class_read_basis`, `int_correction_class`, `int_class_position_read`, `int_class_position`,
  `int_class_corrected`, `int_class_value_candidate`, `int_field_classed`.
- `cmp_`: `cmp_class` (production's values; nothing outside `cmp_*` reads it, pytest `test_cmp_class.py`; not built in CI).

**Filtering the constraint reasons.** `int_text_class_constraint.reason` carries the suffix `; label_only` where the position's category
came from the label fallback, on pass rows too (for example `no_terms; label_only`). Filter with `reason like 'no_terms%'`, not
`reason = 'no_terms'`, or a label-only row is missed.

**Owner files** (in `docs/`): `c2_value_lists.md` (the lists, the roll-up and 16 choices); `c3_class_vocabulary.csv` and `.md` (every
mapping line, production beside it, the unsure lines); `c4_class_differ.csv`, `c4_class_heading_conflicts.csv`,
`c4_class_label_differs.csv`, `c4_class_superseded_sections.csv` (held values); `c5_class_freshness.csv`; `c8_class_constraint_failures.csv`;
`c9_owner_sign_off.md` with `c9_r1_principal_on_equity.csv`, `c9_r2_pik_only.csv`, `c9_r3_preferred_dividend.csv`,
`c9_r4_structured_equity.csv`, `c9_r1d_latest_rows.csv`, `c9_not_reached.csv`; `c10_class_corrections.md` with
`c10_reproduced_class_corrections.csv` and `c10_applied_class_corrections.csv`; `c11_page_sources_agree_production_differs.csv`, `c11_not_yet_explained.csv`,
`c11_vocabulary_leads.csv`. Each is a list to read, not a statement that a value is wrong.

**The class reader (task C7 part 1; a CHECK ONLY).** A second, independent read of each of the 459 vocabulary texts by a model, to
test the mapping lines. It never sets a value and has no dbt model and no seed (`int_text_class_reader` comes only if the owner adopts it
after reading the evaluation; plan: not adopted on agreement alone). Steps, from the repository root, run folder
`warehouse/text_runs/2026-11-30_class_run1/`:
1. `warehouse\.venv\Scripts\python.exe warehouse\scripts\text\export_class_bundles.py <run folder>` (read-only on the warehouse) writes one
   bundle per (fund, source, text) to `bundles/` and `manifest.tsv` (unit key to the vocabulary line; OUTSIDE `bundles/`, never sent). A bundle
   holds the printed text, up to 3 heading paths (cell) or the level and up to 5 cell texts (heading); nothing of ours (no value, rule id,
   fund, issuer, amount). A heading that is an issuer of the fund, or the first words of one, is left out of a path.
2. `propose_rules.py <run folder>\bundles <run folder> <env file> --kind class --dry-run` sends nothing and prints the request count and
   the cost estimate. The real run is paid and needs the owner's go: same command without `--dry-run`; `--limit 20` is a pilot (the units
   already answered are skipped on the next run). Model `claude-sonnet-5-5`, `--max-tokens` 2000 per reply, two requests per unit (option
   lists forward and reversed). The system prompt is cached (prompt caching), so it is paid in full once per order; `usage.csv` records
   `cache_read` and `cache_write`. Cost stop: `--max-usd` (default 4.50; at 2 and 10 USD per million input and output tokens, 0.10 and
   2.50 for cache reads and writes), counted across
   invocations on the same folder; at the ceiling nothing more is sent, what came back is written, exit code 3.
3. `evaluate_proposals.py <run folder> --kind class` (or `evaluate_class_reader.py <run folder>`) writes `evaluation.txt` and
   `class_reader_rows.tsv`: repeat agreement, agreement with the vocabulary, confident-and-different rows (listed in full), invalid replies;
   split by the unsure list. Agreement is between two readers, not correctness. Counts and the dry-run estimate: baseline section C7.

**How to sign a C9 rule** (only on the owner's word, recorded in `docs/HANDOFF.md`):
1. Read the rule's section of `docs/c9_owner_sign_off.md` (if signed, if not signed, what it rests on) and its list.
2. Add one row to `seeds/class_value_rule_signed.csv`: `rule_key` (for example `R2a`; its twin `R2a_unsure_basis` is a separate key and
   is NOT signed with it), `signed_by`, `signed_on`, `note`. A key that is not in `class_value_rule` fails the build.
3. `.\warehouse\dbt.ps1 build --threads 2 --select class_value_rule_signed+` then a full build. `int_field_classed` now applies that key's
   candidates (`applied` true, reason `candidate_signed`). Nothing reads `int_field_classed` yet: for a signed rule to change what
   `cmp_amount`, `cmp_rate` and `cmp_row_set` see, they must be switched to read it (a separate, reviewed change).

**How to run the comparison with production.** `.\warehouse\dbt.ps1 build --threads 2 --select cmp_class` (it needs `fact_observation`
and `int_class_corrected` built). Read the rows with `scripts/text/q_c11_5_results.sql` (agreement per fund and field, strict and after
set-aside) and `q_c11_6_causes.sql` (causes per fund), from `warehouse/` with `scripts/slice5/run_sql_db.py target/warehouse.duckdb
<file> <rows>`. If a cause count changes, `baseline_cmp_class_above` (error) or `baseline_cmp_class_moved` (warn) says so; re-measure with
`q_c11_8_ceiling_yaml.sql`, update var `cmp_class_max` with a reason, and keep `docs/c11_not_yet_explained.csv` equal to the
not_yet_explained ceilings (pytest).

**The stale table `int_text_class_position`.** A database built before task C4's fix round still holds the old position table under
that name (dbt does not drop a renamed model's table). Nothing reads it; `scripts/text/q_c4f_3_position_old_new.sql` (a dated proof of
the rename) is the only query that does and stops working once it is gone. To drop it, with no dbt process running, run one statement in
DuckDB on `target/warehouse.duckdb`: `drop table if exists main.int_text_class_position;`. A new database never has it.

## Industry (text slice I)

Text slice I (2026-12-07; plan `docs/2026-12-02-text-slice-i-plan.md`, its section "As built" lists the departures). It reads the
fund's own industry for each published position from the printed schedule, checks it against the filer's industry subtotals, maps
it to GICS, and lays production's company classification beside it. It changes no amount, rate, name or class. Counts and every
query: `docs/baseline_text_industry_2026-12-02.md` (last section "Summary and limits"). State and open questions: `docs/HANDOFF.md`,
section "State after text slice I".

**What it reads, and from where.**
- The industry text: the heading at the fund's industry level above the position (level 0 for Ares, BCRED, Blue Owl and HPS;
  level 1 for Apollo, whose level 0 is the company group), from `int_position_heading`. Printed as the fund prints it, with
  " (continued)" and footnote marks removed and white space collapsed, case kept (macro `industry_text`).
- The check: the filer's industry subtotals (`int_block_check` blocks whose innermost kind is industry) and, for Apollo, the
  label's industry part (not independent: slice L cuts Apollo's label at the printed headings).
- The text sector: a rule per fund and text, drafted from production's label cache by a script, never in a build.
- The company sector: production's `data/output/company_gics_cache.csv`, read only, by the exact normalised issuer name.
- Production's holdings: the industry models no longer reach `stg_holdings` (slice 7 Task 3 removed the correction bridge, `int_correction_target`). Before it, they reached it by
  way of `int_row_corrected`, `int_field_corrected` and `int_name_corrected`: which positions are published, the corrected fair
  values the block tie sums, and the corrected issuer names the fill matches on. No production industry, sector or GICS value
  reaches them (guard pytest `test_printed_industry_path_reads_production_only_through_the_corrections`, final fix wave
  2026-12-08). Production's industry is read only in `cmp_industry` (comparison), the company path (production's company cache)
  and the marts.

**Why the names are `int_industry_*`.** The plan wrote `int_text_industry_*`. Those names broke the guard pytest
`test_no_text_model_reads_production`: these models sit on the corrected side (the population is `int_row_corrected`, which
reaches production through the correction keys). Controller ruling of 2026-12-07, after the slice C ruling 17 precedent; the owner
has not confirmed it. Condition: `industry_text` comes only from the page and rule models and the label part (test
`int_industry_read_text_from_page`).

**Models, in build order.**

| Model | Grain | What it decides |
|---|---|---|
| `int_industry_heading_rule`, `int_industry_heading_not_industry`, `int_industry_member_rule` | per rule; per not-industry entry; per member rule | The rules as typed columns |
| `int_industry_heading_match` | per published position | The rule in force, the heading at its level, and `heading_reading`: industry, not_industry, no_heading_at_level, no_rule, several_rules |
| `int_industry_corrected_page` | per position a correction made published | The same read on the printed row the correction placed it on |
| `int_industry_read_ungraded` | per published position | `industry_text` and its source; `industry_filled` and `industry_fill_source` (printed, same issuer in the same filing, same issuer in the nearest other filing, else empty with `fill_empty_reason`) |
| `int_industry_block` | per industry block | The block check: tie, what names the block (`named_by`: member by string, else label, else member by rule; order since 2026-12-08), `label_member_differ`, `check_status` (not_tied, no_industry_text, several_industries, no_name, named_same, names_another) |
| `int_industry_read` | per published position | The ungraded read plus `grade` (checked or untested), `checked_by` (route), `industry_block_status` |
| `int_industry_held`, `int_industry_finding` | per held value; per finding id | A block that ties but names another industry, or holds two; label against heading; corrected page against page. Finding id: md5 of fund, constraint and the two rule keys (in the ledger) |
| `int_industry_freshness` | per fund, quarter, issuer or rename | A listing of issuers whose printed industry changed between consecutive quarters; never a value change |
| `int_industry_gics_rule`, `int_industry_gics` | per rule; per published position | `text_gics_sector`, `_industry_group`, `_sub_industry` through the fund's rule; `gics_status` mapped, unmapped, several_rules, no_industry |
| `stg_company_gics`, `int_industry_company_gics`, `int_industry_gics_differ` | per cache key; per position; per differing position | `company_gics_*` from production's company cache (macro `company_name_key`, a SQL copy of production's normaliser); where the two sectors differ (a listing, not a finding) |
| `int_correction_industry`, `int_industry_corrected` | per correction target; per position | The 328 industry corrections decided against the read: reproduced, or held for the owner (owner answer 5: none applied) |
| `int_industry_fund_period_share` | per fund and date | Shares of absolute fair value: printed, filled, checked (by route), text sector, company sector, on `int_row_coverage`'s basis |
| `cmp_industry` | per position and field | This layer against production, one cause per difference (not built in CI) |
| `fact_observation` (`wh_*` columns), `fact_fund_period` (`industry_share_*`) | marts | The warehouse industry beside production's; the shares |

**Rule kinds, files, generator.** All three live in the wrapper copies' `reading_rules` (loader version 17) and are written by
ONE generator, `scripts/text/industry_rules_to_wrappers.py` (`--check` writes nothing; LF bytes; both rule files are `-text` in
`warehouse/.gitattributes`).
- `industry_heading` (file `scripts/text/industry_rules.json`): per fund and dates, the heading level that carries the industry and
  the texts at that level that are not industries, each with its kind (cash, commitments, joint_venture, section,
  structured_finance, vehicle_or_financing: owner ruling 2026-12-09, a fund, vehicle or financing text such as "Investment Funds and
  Vehicles" or "Asset Backed Securities" gives no industry; the issuer fill may still give the company's). Any other heading at the level is read as printed; no text is guessed.
- `industry_member` (same file): a tagged industry member and the printed industry it names, written only where the member does not
  name the heading by string.
- `industry_gics` (file `scripts/text/industry_gics_rules.json`): per fund and text key, GICS sector, industry group and, only where
  the text names one, sub-industry, with `draft_source`. Drafted by `scripts/text/i5_draft_gics_rules.py` from production's label
  cache through a gate (names in the seed `gics_hierarchy`, parents consistent, a GICS name the text names not contradicted);
  `_casefold` marks a case-folded cache match. Since 2026-12-09 two more sources: `gics_name` (the text is itself a GICS name of
  the seed at any level: the row is that name's own sector and group, the cache not read; 9 rows) and `owner_accepted` (proposed by an
  agent from its own knowledge, accepted by the owner in a live session; 17 rows; untested). `scripts/text/i5_redraft_check.py` checks that the stored rows would be drafted
  again unchanged.

**How to add or change a rule** (from `warehouse/`, no dbt running):
1. Edit `scripts/text/industry_rules.json` (heading or member rule) or `scripts/text/industry_gics_rules.json` (a GICS row). Never edit
   the wrapper copies by hand: they are hash-bound. A new layout era gets a new dated rule; two rules of one fund may not overlap.
2. `.venv\Scripts\python.exe scripts\text\industry_rules_to_wrappers.py --check`, then the same without `--check`.
3. `.\load_readings.ps1`, then a full build (`.\dbt.ps1 build --threads 2`). A changed rule changes its key, so finding ids that
   use it change once.
4. Regenerate the owner sheet the rule appears on (scripts below) and re-run the measurement queries.

**Owner sheets** (in `docs/`; each is a list to read, not a statement that a value is wrong):
- `i1_industry_headings.csv` (319 rows, `scripts/text/i1_export_sheet.py`): each text at the industry level with its decision
  (industry or not) and production's industry beside it. Asks: are the vehicle texts industries ("Investment Funds and Vehicles"
  and six more), and is HPS "Structured Finance" an industry.
- `i3_industry_members.csv` (58 rows, `i3_export_sheet.py`): each member rule and what it checks. Asks: is each synonym right (29
  rules carry a string-test question).
- `i5_industry_gics.csv` (297 rows, `i5_export_sheet.py`): each text's proposed GICS row, production's sector split, the draft
  source. Asks: accept, change or map each row, including the unmapped texts and the 28 drafted from a case-folded llm or fuzzy
  cache row. Since 2026-12-08, 10 unmapped texts whose key equals a GICS name in the seed carry `text_is_a_gics_name_unmapped`
  (no mapping is written for them; the owner decides).
- `i6_industry_corrections.csv` (328 rows, `i6_export_list.py`): the corrections with both values. Asks: release the 227 HPS
  "Structured Finance" corrections, which is the same question as the HPS rule above.
No row is graded `owner` yet: the build proceeds with `untested`.

**Ceilings** (`dbt_project.yml`, each keyed by cik, dated comment, measured on the final build of the slice; error above unless
said): `industry_heading_unmatched_max` (0), `industry_text_missing_max`, `industry_filled_missing_max`, `industry_gics_unmapped_max`,
`company_gics_no_cache_entry_max` (a measurement of the exact-key join, not a count of new companies),
`industry_freshness_moved_max` (warn), `industry_correction_outcome_max` (warn) and the pair `no_op|held_for_owner` of
`correction_outcome_max`, `cmp_industry_max` (every fund, field and cause; error above, warn on any change),
`fact_fund_period_industry_shares_outside_max` (warn). Task I3 moved HPS's `block_no_membership_max` (677 to 11) and
`block_layout_findings_max` (3 to 1). Never raise one to make a build pass.

**How to run the measurement queries.** From `warehouse/`:
`.venv/Scripts/python.exe scripts/slice5/run_sql_db.py target/warehouse.duckdb scripts/text/<query>.sql <max rows>`. The summary
per fund is `q_i9_1_summary.sql`, the comparison per fund and field `q_i9_2_cmp_summary.sql`; each baseline section names its own
`q_i<task>_*` queries. `q_i5b_15` and `q_i5b_11` call macros and are compiled with dbt first (headers say how).

**The CI fixture** exercises an industry heading, a "(continued)" repeat, a not-industry section, a tied block named the same, a
tied block that names another industry (a held row and a finding whose id is compared across two builds) and unmapped texts
(`tests/ci_fixture_expected_industry.sql`, `ci/README.md`). It does not build `cmp_industry` or the marts.

**What this slice does not show.**
- That an industry is right. A position is `checked` when its rows tie to the filer's industry subtotal and the subtotal's label or
  member names the same industry. A tie shows the rows add up to the filer's own subtotal, not that the heading names the
  company's industry. Only the `member_string` route tests the name independently of the heading read; the label route agrees by
  construction (the block opens at the heading equal to the label), and the member_rule route too (the rules were written from the
  same headings). The route order was changed on 2026-12-08 after the whole-branch review: `member_string` is now recorded first,
  then label, then member_rule (label came first before and hid `member_string` where both held). The grade did not change; the
  share checked by an independent name test rose for the funds whose blocks carry both a label and a naming member. Checked
  positions by `member_string` / label / member_rule (`q_fin_1_route_by_fund.sql`): Apollo 4,356 / 1 / 0 (was 0 / 4,357 / 0), HPS
  4,280 / 76 / 3,802 (was 2,790 / 1,566 / 3,802); Ares, BCRED and Blue Owl unchanged (no label route). Latest-date checked share
  by `member_string` (`q_fin_5_shares_by_route.sql`): Apollo 96.43 pct (was 0), HPS 91.56 pct (was 0; label 6.39). Even on
  `member_string` the test is a string test between two things the same filer wrote: a filer who mislabels both the same way passes.
  Five tied blocks carry a label and a member that name different things (`label_member_differ`; Apollo 1, Blue Owl 1, HPS 3,
  `q_fin_2_label_member_differ.sql`): a question for the owner, not a finding.
- Offsetting errors inside one block, a member worth 0, a misnamed heading whose member is misnamed the same way.
- That a GICS mapping is right: every rule is an unreviewed draft copied from production's label cache, so agreeing with
  production's label path is by construction. The repository's GICS list is older than current GICS.
- That production's company label is right; the exact-key join also misses companies the cache holds under another spelling.
- That a filled industry is right: a fill assumes a company has one industry across its positions and filings.
Agreement of two readings, or with production, is consistency, not correctness. No page was read by a person.

## Where this work lives (since 2026-11-23)

The warehouse work moved from branch `ensemble-fp-experiment` in the main checkout to branch
`warehouse-dbt`, in the git worktree `.claude/worktrees/warehouse-dbt` (owner decision 2026-11-23,
cut at e44f990c). Four folders in that worktree are junctions (links) to the main checkout, shared
inputs that are not copied: `warehouse\.venv`, `warehouse\data\filed`, `data\output` and
`.superpowers`. Remove them with `rmdir` (not a recursive delete) before removing the worktree.

Two operating notes:

1. A fresh Windows checkout can write wrapper files with CRLF line endings. Since slice 4 the
   wrapper-drift check hashes the text with CRLF read as LF, so this no longer raises a false
   "production wrapper changed". After pulling this change into an existing checkout, run
   `.\warehouse\load_readings.ps1` once (the recorded hashes changed format).
2. A seed that gains a column needs `.\warehouse\dbt.ps1 seed --full-refresh --select <seed>` once in an
   existing database. A new database needs nothing.

## Totals

The totals slice reconciles each fund's printed subtotals against the positions printed in their blocks. The measurements of
2026-11-30 are in `docs/baseline_totals_2026-11-30.md`; their queries are in `scripts/totals/` (prefix `q_t0_`, read-only). A
tie of sums is consistency, not correctness. The baseline's "Holdout" section lists, per fund, the two filings layout rules
may be written from and every other filing (`scripts/totals/holdout_2026-11-30.csv`). Do not read blocks of a holdout filing
before task T5's single acceptance run.

Task T1 made a filer's tagged totals `aggregate` (row role rule 10, seed `aggregate_axis`; an axis counts only under the
prefix us-gaap or us-gaap-supplement since T2). Task T2 describes every aggregate in `int_aggregate`, one row per aggregate
context (rules 4, 5, 6 and 10): how it was recognised (tag, label, sum), its level (total, subtotal, cross_subtotal,
unknown), its kinds and members or its label, its fair value (the finer precision where two facts differ), the other facts
it carries, its twin and a block key that leaves out the accession. A twin is one amount under two member names of the
class axis (ruling 9); two equal industry, issuer or affiliation totals are two totals. A model that sums aggregates takes
only rows with `twin_of` null; among those, (accession, block_key) is unique (a label row's key carries its other members,
such as a JV's entity member, ruling 10). `part_of` is always null: no rule says a member is part of another. Counts in the baseline, section T2.

Task T3 places aggregates on the printed page. `int_page_total_row` has one row per printed row of a schedule table that
carries a visible investment fair-value fact (seed `concept_map`) and is not a position's row (any position, published or
not; a row whose fair-value context is a position or a comparative is not a total row, rulings R11 and R13). It gives the
row's fair-value context, the printed label (the first non-empty cell; null when that cell is a number, a percent or an
empty marker such as `$` alone: an unlabelled subtotal), `label_kind` (total and cash read the seed `role_pattern` patterns
r4_total and r5_cash_bucket; other; none), the printed fair value, the context's role, and from `int_aggregate` the level,
kinds, members, twin and block key. `status`: `aggregate`; `context_unresolved` (a finding); `not_period_end` (a count);
`entity_schedule_total` (a JV or subsidiary schedule's own total on an entity axis, seed column `aggregate_axis.entity_axis`,
outside the filing's first schedule, in a schedule with no published position's row (ruling 14); a count, ruling R7);
`context_not_aggregate` (any other role, including an entity-axis total inside the fund's schedule; a finding);
`several_contexts` (two fair-value contexts on one row; none today). `int_page_total_row_finding` lists the findings with an
id from fund, date, status, the schedule's identity (as for block ids, since 2026-12-01; before, the table ordinal)
and the printed label (or the context's label or members; an empty text falls through to the next), never the accession; the CI
fixture compares the ids of two builds. Each status but aggregate has a ceiling. A total tagged on a position context is not
seen here. Counts in the baseline, section T3.

Task T4 lets total rows close sections in the heading model (no role, amount or correction changes). `int_page_heading_total`
holds the printed total rows before corrections (the aggregate rows of `int_page_total_row`, from macro `page_total_row_core`)
with a label key, the innermost kind and its member key; `int_page_heading_close` says how each closes (`close_by`, first that
applies): `label_match` (the label less "total" equals an open heading above), `fund_total` (every level), `member_match`
(the row's own member names an open heading), `kind_level` (the level the kind's headings hold in the schedule), else
`close_unmatched` (closes nothing, counted). `int_position_heading` drops a heading from a position's path when a closing
row of its level or higher lies between them. `int_page_heading` also takes a text row whose facts are all on aggregate
contexts or nil, above a position, as a heading (`heading_with_facts`), and treats a page-top repeat as a new section when
a total closed the earlier one (`page_top_repeat_closed`). Published issuer, instrument, category, lien, type and issuer
kind moved on 0 positions. Counts and every moved column in the baseline, section T4.

Task T5 decides which printed rows belong to each printed total's block (it sums nothing; T6 does). `int_block` has one row per
printed total row of status aggregate whose aggregate is not a twin, with `membership_status` (`determined`, `line_item` for a
printed line such as a cash bucket, `no_membership`) and what decided it; `int_block_member` lists the members (printed
positions after corrections, published or not, and printed lines); `int_block_open` says how each block opens. General steps
first: a fund total holds every position above it in its schedule; a total whose heading T4 matched (label or member) holds the
positions between that heading, taken back over its "(continued)" repeats, and the total. Per-filer layout rules (wrapper rule
kind `block_layout`, loader version 15) describe what the general steps cannot: how an unlabelled subtotal opens, label words
that differ from the heading's, affiliation printed inside class sections, members printed in another schedule, a printed line
that belongs to a block. A layout rule never changes an amount. Edit the rules in `scripts/totals/layout_rules.json` only, then
`warehouse\.venv\Scripts\python.exe warehouse\scripts\totals\layout_rules_to_wrappers.py --check` and without `--check`,
`.\warehouse\load_readings.ps1`, a full build. Every rule names the fitted filings it was written from (`fitted_from`); the
holdout acceptance run is `scripts/totals/q_t5_acceptance.sql`. Counts in the baseline, section T5.

How to change a layout rule, step by step (from the repository root, no dbt running):
1. Edit `warehouse/scripts/totals/layout_rules.json` (the generator input; never edit the `block_layout` entries of a wrapper
   copy by hand). A rule is {cik, valid_from, valid_to, parameter}; `parameter.layout` is one of `unlabelled_open`,
   `label_heading`, `affiliation_in_class`, `other_schedule`, `line_member`, and `parameter.fitted_from` lists the filings the
   rule was written from. A new layout of an older period gets a new DATED rule (valid_from, valid_to), not an edit of the
   open one. The rules of 2026-11-30 are open-dated (valid_from and valid_to empty) and carry no date of writing;
   "dated" means the next version sets valid_from (and the open one gets valid_to). Until then the commit date is the only
   record of when a rule was written (review minor 7, 2026-12-01).
2. `warehouse\.venv\Scripts\python.exe warehouse\scripts\totals\layout_rules_to_wrappers.py --check` (writes nothing; exit 1
   if anything would change), then the same without `--check` (rewrites the rule file in canonical LF form and the
   `block_layout` entries of each wrapper copy, through the loader's own checks).
3. `.\warehouse\load_readings.ps1` (reloads the wrapper copies; loader version 15 knows `block_layout`).
4. A full build (`.\warehouse\dbt.ps1 build --threads 2`), then re-run `scripts/totals/q_t5_acceptance.sql` and the T6 counts.
A layout rule decides which rows belong to a block. It never changes an amount, and nothing is corrected from a total.

Holdout discipline. A rule is written from FITTED filings only (`scripts/totals/holdout_2026-11-30.csv`, role `fitted`; the
two latest filings per fund at 2026-11-30). Filings of role `seen` (three 2026-03-31 filings the measuring run read) may
not be used to write rules, and are reported apart. The acceptance run reads the holdout once, after the rules are
committed; a rule is not edited after seeing the holdout. A layout the holdout shows undescribed gets a new dated rule
version, and the filings it is written from lose their holdout role (record them in the holdout file in the same commit).
`pytests/test_block_layout_rules.py` checks every `fitted_from` against the record; `tests/int_block_layout_rule_fitted.sql`
checks each rule decides at least one block in its fitted filings.

What the holdout tests (final fix wave, ruling 23, 2026-12-01). The holdout tie rate (99.2 pct, 8,094 of 8,162 determined
blocks) is unseen evidence for the 27 per-fund layout rules only. The general membership and section-closing steps of T4
(label_match, member_match, fund_total, the page-top continuation fix) were revised while holdout page layouts were in
view, before the acceptance run, so for blocks a general step decides the holdout rate is not unseen evidence. Split by
the recorded `membership_source` (`scripts/totals/q_tf_5_holdout_split.sql`): blocks decided by a layout rule tie 7,177
of 7,223 (99.36 pct); blocks decided by a general step tie 917 of 939 (97.66 pct). A rule-decided block can still depend
on T4's section closing, which the split cannot see. A tie is consistency, not correctness.
Those figures are as accepted 2026-12-01. Re-measured 2026-12-07 with the same query on the full build of text slice I task I9:
holdout determined blocks tie 8,381 of 8,456 (99.11 pct); layout rule 7,478 of 7,527 (99.35 pct), general step 903 of 929
(97.20 pct). Since 2026-12-01 filings moved from holdout to fitted (Blue Owl four in PR 33 on 2026-12-07, HPS two in slice I
task I3), and the holdout gained blocks the read-layer defects (PR 27) and the HPS unlabelled-subtotal rule made determined. The
HPS rule's own holdout result is 545 of 545 (baseline_text_industry, section 10).

Task T6 sums the blocks. `int_block_check` has one row per `int_block` row: the printed total (`filed_value`), the members'
fair value after corrections (`our_sum`, on the PRINTED basis: unpublished printed positions count, shown in
`members_unpublished` and `unpublished_sum`), the difference, the printing unit and the difference in units, a `status`
(`ties` at exactly 0 units, `not_tied`, `partial` and `empty` when members lack a counted value, `no_membership`,
`line_item`) and, on misses, computed `hints` (`equals_one_member`, `equals_adjacent_row`, `equals_row_in_block`,
`neighbour_offsets`, `multiple_of_1000`, `scale_slip_1000` (T7 fix round 1), `rounding_1_2_units`, or `none`) with the rows they matched. `filing_role` comes
from the holdout record (`stg_totals_holdout`). Each block has a `block_id`: md5 of fund, date, the schedule's identity
(`fund`, or a JV's entity member; the ordinal only as a fallback) and the block key, plus the label key only where two
printed rows of one filing share a block; never the accession or a table ordinal it can avoid. `int_block_finding` gives
one finding per block that does not tie (its id is the block's id) and one per fund and layout over the blocks with no
membership; the CI fixture compares the ids across two builds. A reworded label can still give a new id. A tie is consistency, not correctness; nothing is corrected from a total. Counts, hints and the agreement
with the fund-level check in the baseline, section T6.

Task T7 proves the check finds known errors by seeding them. The check's logic is the macro `block_check`
(`macros/block_check.sql`); `int_block_check` calls it once on the real membership, with output identical to T6's
(`scripts/totals/q_t7_1_identical.sql`). The seeded errors are `scripts/totals/seeded_errors_2026-11-30.csv` (one row per
case: drop, duplicate, change or move, on a FITTED filing; read as a source, `stg_totals_seeded_error`, var
`totals_seeded_error_file`) and their expected results per affected block `scripts/totals/seeded_errors_expected_2026-11-30.csv`
(`stg_totals_seeded_error_expected`), written and committed before the trial was first run. `int_block_seeded_trial`
applies each case alone to a copy of its filing's membership (drop, duplicate, move: one block) or position values (change:
every block holding the position), runs the macro on the copy and compares status, difference in printing units and hints
with the expectation; a block the case changed that the expectation does not list fails too. The real models are never
touched (`tests/int_block_seeded_trial_real_untouched.sql`). Do not edit an expectation to make a case pass: a case that
fails is a finding about the check. The cases are the test set of the agent of task T9. The CI fixture runs its own four
cases (`ci/fixture/totals_seeded_errors*.csv`). Cases, results and what the check cannot find in the baseline, section T7.

Task T10 publishes the reconciliation numbers in `fact_fund_period` (grain unchanged, one row per fund and report date):
`filed_total`, `published_row_sum` (this layer's published positions after corrections, on the basis; not production's
`published_fair_value`), `published_row_difference`, `basis` (`with_cash` or `ex_cash`, the existing fund rule), the
blocks of `int_block_check` at the date by status (`blocks`, `blocks_tied`, `blocks_not_tied`, `blocks_partial_or_empty`,
`blocks_no_membership`, `blocks_line_item`), `fund_total_block_status` (the T6 fund-total block's status) and
`fund_total_agreement` (agree or disagree with the row-sum check). Every null carries its reason in `reconciliation_note`
(`no_filed_total`, `no_rows_read`, `no_blocks`, `no_fund_total_block`, `unresolved_total_row`, `candidates_differ`). The
sums come from macro `fund_period_sum_rows` (the sum check's sums; `sum_not_tied_rows` keeps its not-tied rows). T10 also
fixed macro `filed_total_excludes_cash_declared`: the caller's `cik` had bound to the rule table's own column, so every fund
was treated as declaring the ex-cash basis; no tie changed (baseline, section T10).

Task T11 lays production's fair values on the same blocks, comparison side only: `cmp_block` has one row per determined
block with this layer's and production's sums of the same members (production's value per member through `cmp_row_set`,
on accession and context id), both differences, the members production has no row for and their `cmp_row_set` cause,
production rows printed inside the block's span that are no member, a status per side and a computed
`production_miss_cause`. It reads production only through `cmp_row_set`; no model outside `cmp_` reads it
(`pytests/test_text_models_no_production.py`). Nothing is written to production. Counts and the production-only misses in
the baseline, section T11.

Task T8 is the ledger (section "Ledger" below). Task T9 is the block agent: an LLM reads one block that does not tie and
proposes a probable cause, the printed rows it relies on and a kind of fix; it changes no data. The chain (bundles, the
paid run, the evaluation on seeded errors first, the recorder of proposals) is in section "Names", paragraph "Kind block";
the run of 2026-12-01 is in the baseline, section "T9 part 2". Its proposals are NOT recorded in the ledger until the owner
says so.

Models by task (grain):

| Task | Models (grain) |
|---|---|
| T1 | rule 10 in `int_role_structure` and `int_source_row` (per context); seed `aggregate_axis` (per axis) |
| T2 | `int_aggregate` (per aggregate context) |
| T3 | `int_page_total_row` (per printed total row), `int_page_total_row_finding` (per finding id) |
| T4 | `int_page_heading_total` (per printed total row, before corrections), `int_page_heading_close` (per closing row); changes to `int_page_heading`, `int_position_heading` |
| T5 | `int_block_layout_rule` (per layout rule), `int_block_open` (per block), `int_block_member` (per block and member), `int_block` (per printed total row of status aggregate, not a twin) |
| T6 | `stg_totals_holdout` (per filing), `int_block_check` (per block), `int_block_finding` (per finding id) |
| T7 | macro `block_check`; `stg_totals_seeded_error` (per case), `stg_totals_seeded_error_expected` (per case and block), `int_block_seeded_trial` (per case and block) |
| T8 | `stg_ledger_decision_hash`, `stg_ledger_decision` (per decision), `ledger_finding` (per finding), `ledger_orphan_decision` (per decision), `ledger_state` (per finding) |
| T9 | no model: scripts and the run folder `text_runs/2026-11-30_block_run1/` |
| T10 | new columns in `fact_fund_period` (per fund and report date) |
| T11 | `cmp_block` (per determined block) |

Which side each totals model is on. Read side (before corrections): `int_aggregate`, `int_page_heading_total`,
`int_page_heading_close`, and the T4 changes to `int_page_heading` and `int_position_heading`. Corrected side (they read
`int_row_corrected`, `int_field_corrected` or `int_name_corrected_page_cell`): `int_page_total_row` and its findings,
`int_block_open`, `int_block_member`, `int_block`, `int_block_check`, `int_block_finding`, `int_block_seeded_trial`, the
T10 columns of `fact_fund_period`; `int_block_layout_rule` reads rule data only. The ledger reads the finding models of
both sides. Comparison side: `cmp_block` only, the one totals model that reads production (through `cmp_row_set`); no
model outside `cmp_` reads it (`test_cmp_block_is_read_by_no_other_model`). No pytest pins the read and corrected sides
of the other totals models; this paragraph is the record.

## Ledger

Task T8 of the totals slice built the warehouse's own findings ledger; its contract is `ledger/README.md`. `ledger_finding`
has one row per finding of every finding model (listed once, in macro `ledger_finding_sources`), with an id prefixed by the
model's name and `seen`, the numbers that define the finding. Decisions (proposal, disposition, fix_recorded,
check_repair_request) are JSON lines in `ledger/decisions/`, written only by `ledger/record_decision.py`, which also
records each line's hash in `ledger/decision_hashes.txt`; the build fails on a line added, deleted or edited by hand.
`ledger_state` gives each finding its state (open, proposed, disposed, reopened when the numbers changed after a disposition
or a fix, check_repair_requested, fix_recorded, resolved when no longer produced with a known cause (a fix, an id
change or, since 2026-12-01, a check repair), not_produced when
no cause is known). An agent may only propose, but `by` is self-declared (the harness must set it). The
ledger does not drive sign-off and writes nothing to production; a recorded decision can be wrong. The store was empty at
the end of T8 and is still empty at the end of the slice (T12): no decision has been recorded, the agent's proposals of
T9 included.

The contract (fields, kinds, states, carry-forward, who may record what, how to record) is `ledger/README.md`; read it
before recording anything. In short: record only with `ledger/record_decision.py` (it copies `seen` from the last build
and prints when that build was written); `verify` checks the hash list and every line against the contract; a changed
mind is a new decision. Findings: `ledger_finding`; states: `ledger_state`; decisions whose finding is gone:
`ledger_orphan_decision`. A text finding's `seen` holds its position count, so a disposition reopens when a quarter adds
a position to the group (controller ruling 21; an owner question).

## Before a batch (slice 7 Task 6)

Three loops are not guarded by a test (the inputs from outside `warehouse/`, the manager brand seed, the rate text rules in the
wrappers), and each build leaves a record. In order, from `warehouse/` unless stated:

1. `.venv\Scripts\python.exe scripts\input_pins.py record target\pins.json` hashes every file outside `warehouse/` that the last
   build read (the list comes from `target/manifest.json`, so run `.\dbt.ps1 compile` first if models were never compiled, as a
   selective build leaves them without code). At the end of the batch, `input_pins.py check target\pins.json` prints what changed
   (`changed:`, `added:`, `removed:`) or `no input changed`, and exits 1 when an input changed and 2 when a pattern is empty or a node is not compiled. `record` prints the file count per pattern,
   also pins the loader's inputs outside `warehouse/` (`data/readings/_manifest.json`) that no pattern covers and says so, and
   fails (exit 2) on a pattern that matches no file or when an enabled model or test has no compiled code.
2. `python scripts\make_manager_brand_seed.py --check` (the machine's python, from the repository root as
   `python warehouse\scripts\make_manager_brand_seed.py --check`; it imports `pipeline/config.py`, read only). Writes nothing;
   prints the CIKs on which `seeds/manager_brand.csv` differs from `CIK_TO_MANAGER_BRAND` and exits 1. It never rewrites the seed.
3. `.venv\Scripts\python.exe scripts\text\accepted_rules_to_wrappers.py --check` (needs `target/warehouse.duckdb`): exits 1
   when a wrapper copy would change.
4. `.venv\Scripts\python.exe scripts\corrections_copy.py check`, run from the repository root as
   `warehouse\.venv\Scripts\python.exe warehouse\scripts\corrections_copy.py check`: reports what production changed in its
   corrections since the copy. Exit 1 when it changed.
5. The loader: `.\load_readings.ps1`.

After a FULL `.\dbt.ps1 build` (no `--select`, `--exclude` or other option that narrows it), `scripts\record_build.py` writes
`build_history/<time>.json`: the totals, the commit, the readings manifest keys and every test that did not pass or holds a count.
A partial build is refused. A build with errors, failures or skipped nodes is recorded (those counts in `totals`, and each such model, seed or test in
`tests` with its status) and the script exits 2. A build run with `--vars`, or whose readings were written after it started, is
refused. The view `build_test_change` (on since 2026-12-17: `build_history_enabled` is true; the first file, `build_history/2026-12-17T223624.json`, is the full build of 1,598 s with 2 warnings, so the view has no rows until the second) lists what moved between the last two files;
`change` is `started`, `stopped` or `moved`, and `not_run` (skipped in the later build: a failure above it kept it from
running) or `run_again` (skipped before, not after), so a failed build does not read as tests that started failing or as
nothing changed. It is read by no model and is not a ledger finding source.

## One-fund build and before/after comparison (slice 7 Part 1)

`scripts\one_fund_build.py --cik <10 digits> --work <empty folder>` builds one fund into its own database (about 6 to 11 minutes;
Apollo 403 s on 2026-12-17). Failing tests are expected (counts pinned for five funds); compare them with the fund's earlier one-fund build.
`scripts\compare_builds.py <left> <right> [--cik C]` lists differing rows per table. A one-fund build is compared only with a one-fund
build of the same fund: against the full build the models named in `docs/slice7_one_fund_build.md` differ by design.
`docs/slice7_before_after.py <before> <after>` explains each differing table (columns that changed) and runs the four checks
(observation values outside correction-id columns, published values, finding ids, decisions); its output for Part 1 is
`docs/slice7_before_after_output.txt`. The account is `docs/slice7_part1_account.md`.

## Clearing loop (slice 7 Part 2)

The plain-code foundations of the ledger-clearing loop, in `scripts/clearing/`. Nothing here calls a model, records a decision or
clears a finding; no command runs the loop yet (that is Part 3). Spec `docs/2026-12-18-slice-7-part2-spec.md` (sections 1 to 3
built), plan `docs/2026-12-18-slice-7-part2-plan.md`, account `docs/slice7_part2_account.md`.

| Module | What it does |
|---|---|
| `facts.py` | every query the loop makes against a build database; the rest read builds only through it |
| `settings.py`, `settings.json` | the loop's thresholds (locked by gate F2: changing one is a gate change) |
| `runs.py` | where a batch keeps its run record (`runs/`) and its scratch builds (`target/scratch/`) |
| `events.py` | the event log: one JSON line per step of an attempt, one writer |
| `case_folder.py` | builds the investigating agent's case folder for one finding from the fund's baseline build |
| `guard.py` | the path guard: the agent may read only its case folder and write only `package.json` |
| `requests.py` | answers the agent's requests for more material from an allow-list, and keeps the trace |
| `package.py` | the fix package: form, validator, converter to warehouse corrections and wrapper rule entries |
| `trial.py` | the fund's baseline build and each attempt's trial build, from copies of the corrections and wrappers |
| `gates.py`, `gates_fix.py`, `gates_close.py` | the gate runner, fix gates F1 to F9, closure gates C1 to C6 |
| `signature.py` | eight yes/no questions; any yes sends the package to the owner |
| `judge_case.py`, `scoring.py` | a judge's case folder (allow-list) and the scoring of a judge test, with its harness checks |

For `scoring.score`, `write`, `recompute` and `verify`, pass `expected_judges=tuple(judges)` from the experiment configuration
and `runs` from the same plan. Keep that configuration independent of the results. An unexpected judge or a judge missing
from every case invalidates the record. A missing response on one case leaves that case and run unscored.

Two commands a person runs, from `warehouse/`:

1. `.venv\Scripts\python.exe -m pytest -q pytests` (the loop's tests are the `test_clearing_*` files; `-k clearing` runs only them).
2. `.venv\Scripts\python.exe ci\run_fixture_build.py --work <empty folder>`: the CI fixture build, including the facts contract step
   (every query of `facts.py` runs against the fixture build).

The real-data pieces (`trial.run_baseline`, a trial) call `scripts\one_fund_build.py`; a one-fund build takes about 6 to 11 minutes (Apollo 387 s on 2026-12-20).
