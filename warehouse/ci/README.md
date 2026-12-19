# CI fixture build

A build of the new pipeline on an invented fund, small enough to keep in the repository. It runs in the
`warehouse` job of `.github/workflows/ci.yml` and can be run the same way locally. It needs none of the
repository's data: nothing under `data/` or `warehouse/data/` is read.

## Run

From the repository root, with the Python that has dbt installed beside it:

    warehouse\.venv\Scripts\python.exe warehouse\ci\run_fixture_build.py --work <empty folder>

In CI: `python ci/run_fixture_build.py --work "$RUNNER_TEMP/warehouse_ci"` (from `warehouse/`). Without
`--work` it makes a new temporary folder. The folder must be new or empty and outside `data/`,
`warehouse/data/`, `warehouse/target/` and this fixture. Exit code 0 only when every step passes.

## What it does

| Step | Command | Writes to the work folder |
|---|---|---|
| 1 | the filed parser on `fixture/raw/` (`--raw`, `--out`, `--scope-file`) | `filed/` |
| 2 | the readings loader on `fixture/wrappers/`, `fixture/production_wrappers/` and `fixture/corrections/` | `readings/` |
| 3 | an empty Parquet file with the column names and types in `fixture/output/private_markets_holdings.columns.csv`, and a header-only `fund_financials.csv` | `output/` |
| 4 | `dbt run --select stg_v05_scope stg_holdings stg_fund_financials` | `ci.duckdb` |
| 5 | `dbt build`, selection below, `--indirect-selection cautious` | `ci.duckdb`, `target/`, `logs/` |
| 6 | `dbt run --empty --select cmp_row_set cmp_excluded_quarter` | same |
| 7 | `dbt test --select test_type:unit path:tests/baseline_production_wrapper_changed.sql path:tests/baseline_wrapper_copy_changed_since_load.sql path:tests/baseline_correction_store_changed_since_load.sql` | same |
| 8 | (text slice L task L10) a second build: the parser and the loader again into `second/`, then `dbt build --select +int_text_name_finding` without tests on a new database file; the script compares the sorted `finding_id` lists of the two databases and fails if they differ or are empty | `second/` |
| 9 | (slice 7 Part 2 Task 4) clearing facts: every query of `scripts/clearing/facts.py` (`facts.check_schema`) runs against the first build's `ci.duckdb` with arguments that match nothing; the step fails on any error, printing each. It checks that the models and columns the clearing loop reads exist, not what they mean | nothing |

Step 8 (text slice L task L10): the name finding ids across two builds of the fixture. An id is the first 16 hex
characters of the md5 of the fund, the constraint and the keys of the page rule and the label rule, and a rule key
hashes what the rule reads, not its evidence or counts. The second build starts from the fixture again, so the rule
ids are made again too. The fixture has three name findings (N4, N5, N9); the three ids are the same in both
builds. It shows the ids do not depend on the build; it does not show they are stable across a real quarter. The
rate findings (`int_text_rate_finding`) are not compared: the fixture has no rate text rule, so that model has no
rows, and a cheap rate rule does not exist (a rate text rule needs printed rate cells, a column legend and a
reference rate series). Rates stay untested in this respect.

Last local run (text slice L task L10, 2026-11-28, new empty folder): step 4 `PASS=3`; build `PASS=972 WARN=5 ERROR=0 TOTAL=977`
(was `PASS=967 WARN=6 TOTAL=973` before task L10: four nodes more, the names test and the three constraint tests N1 to N3 that are no longer
`baseline_`; the sixth warning, the old N2 position with no issuer, is gone); empty run `PASS=2`; step 7 `PASS=105`; step 8 (second build) `PASS=66`, three finding ids identical.

Text slice L final fix wave (2026-11-28, new empty folder): build `PASS=986 WARN=5 ERROR=0 TOTAL=991` (the three corrected-basis models and
their tests, the N6/N3 case test, one N2 test in place of two); empty run `PASS=2`; step 7 `PASS=106` (unit test
`int_name_corrected_constraint_cases`); step 8 `PASS=66`, three finding ids identical. The names test now also expects c-27 (status
`no_page_row`, the label's values) and c-91's explicit empty instrument row.

Text slice L task L11 (2026-11-29, new empty folders). Part B: build `PASS=994 WARN=5 ERROR=0 TOTAL=999`, step 7 `PASS=107`, step 8 `PASS=66`, three
ids identical; c-27 and c-91 are placed on their printed rows after corrections (`name_no_page_row_max` 2 -> 0; c-27's label instrument is withheld,
ruling 19). Fix round 1: build `PASS=995 WARN=5 ERROR=0 TOTAL=1000` (test `int_text_name_unparsed_listed`), step 7 `PASS=107`, step 8 `PASS=66`, TWO
finding ids identical: fund 3 c-3's label is unparsed, so its N4 is not applicable (ruling 38) and the N4 finding is gone (N5 and N9 remain). No
fixture position now has status `no_page_row` end to end (review M6, skipped).

Text slice C task C2 (2026-11-29, new empty folder): build `PASS=1035 WARN=5 ERROR=0 TOTAL=1040` (40 more nodes: the five class seeds, `int_class_rollup`
and their tests, which need no fixture data), step 7 `PASS=107`, step 8 `PASS=66`, two finding ids identical. Fix round 1 (on the head
after task C1's fix round): build `PASS=1041 WARN=5 ERROR=0 TOTAL=1046` (`int_class_rollup_resolved` and its tests; the drift test
`cmp_class_prod_value_drift` reads a mart and is not built here), step 7 `PASS=108`, step 8 `PASS=66`.

Text slice C task C3 (2026-11-29, new empty folder): the fixture wrappers gain `class_text` rules (fund 1: six instrument texts, one of
them conditional on a structured heading that the fixture never prints, and one heading rule with states_no_class; fund 3: one text).
Fund 3's "First Lien Secured Debt - Revolver" is left unmapped on purpose; the fixture's var `class_text_unmapped_max` is
`{"0000000003": 1}`. Build `PASS=1071 WARN=5 ERROR=0 TOTAL=1076` (the vocabulary models, the screen seed and their tests), step 7
`PASS=110` (the two new unit tests), step 8 `PASS=66`, two finding ids identical. Fix round 1: build `PASS=1074 WARN=6 ERROR=0
TOTAL=1080`, step 7 `PASS=111`, step 8 `PASS=66`. The sixth warning is `class_text_conditional_unfired` listing fund 1's "Class A
notes" (its rule is conditional on a structured heading the fixture never prints), so the listing runs on a real row.

Text slice C task C4 (2026-11-29, new empty folder): fund 3 gains one heading rule ("Zephyr": debt_unspecified, first_lien, revolver), so
c-2 and c-3 have a refined category (cell loan under a debt_unspecified heading), an agreeing lien and a differing type (the cell's
term_loan published, the heading's revolver held: one class finding), and c-4 takes its category and type from the heading alone.
Fund 1's c-10 is a cash row with no class text (category cash, source role); c-27 is read by the after-corrections entry point.
`tests/ci_fixture_expected_class.sql` checks these. The fixture passes its own class ceilings (`class_no_category_max`,
`class_held_max`, `class_no_value_max`). Step 8 also compares the class finding ids (`int_text_class_finding`). Build `PASS=1118
WARN=6 ERROR=0 TOTAL=1124`, step 7 `PASS=112`, step 8 `PASS=71`, two name finding ids and one class finding id identical.

Step 6 (slice 3): `--empty` makes dbt build the two comparison models with no rows. They read the
pipeline's `data/output/`, which CI does not have, so their data cannot be built here. The unit test
of `cmp_amount` (`cmp_amount_cause_rules`), and since slice 4 that of `cmp_rate` (`cmp_rate_cause_rules`),
need them to exist so they can read their column types; the empty build gives them that. No data test
of theirs runs. `cmp_amount` and `cmp_rate` themselves are not built in CI.

dbt runs on its own profile target, `ci` (`warehouse/profiles.yml`), whose database file is set by the
script (`WAREHOUSE_CI_DUCKDB`); it never touches `target/warehouse.duckdb`. Every path reaches dbt through
`--vars` (`filed_dir`, `readings_dir`, `thresholds_file`, `output_dir`, `wrappers_dir`,
`production_wrappers_dir`, `corrections_dir`, `fx_rate_file`); no model is edited. The script
also passes `ci_fixture: true`, which switches on `tests/ci_fixture_expected_roles.sql`,
`tests/ci_fixture_expected_amounts.sql`, `tests/ci_fixture_expected_rates.sql` and (slice 5 Task 6)
`tests/ci_fixture_expected_corrections.sql` and (text slice L task L10) `tests/ci_fixture_expected_names.sql`, and sets
`DBT_SEND_ANONYMOUS_USAGE_STATS=false` and `--no-version-check`. It also passes `label_unparsed_max` (a command-line var
replaces the whole var): the project's var holds the five funds' ceilings, the fixture's third fund has one label that is
unparsed on purpose, so the fixture's own var is `{"0000000003": {"head_brand_not_found": 1}}` (keyed by cik then reason since the
final fix wave of text slice L). Likewise `name_no_page_row_max` `{"0000000001": 2}`: c-27 and c-91 are published only after corrections
and have no printed row. The selection is written once, in
`run_fixture_build.py`.

## What it covers

- The parser and the loader end to end on fixture inputs, through their command lines.
- Step 5 selects: `path:models/staging/filed`, `path:models/staging/readings`,
  `path:models/staging/stg_v05_scope.sql`, `path:models/staging/stg_fx_rate.sql`, `resource_type:seed`,
  `path:models/intermediate/*/int_*.sql` (the models sit one folder down since 2026-12-11), `path:models/observation` and
  `path:models/marts_warehouse` (slice 6 S2 and S3; they read int_* models only), and four hand-written tests that read no model
  (`int_source_row_text_patterns`, `concept_release_unmatched_fixture`,
  `concept_rule_namespace_gaps_fixture`, `filed_one_filing_row_per_folder`). It excludes
  `path:tests/baseline_*.sql` and (slice 5 Task 3) `tag:baseline_ceiling`, the generic baseline tests on the
  correction models, whose ceilings are measured on real data. Since slice 6 S7 (2026-12-15) every pinned test (macro `pin_config`)
  carries the tag `baseline_ceiling`, the generic `baseline_normalised_unresolved` tests included: the fixture no longer runs them, so
  its six standing warnings fell to one (last run: build `PASS=2013 WARN=1 ERROR=0 TOTAL=2014`, the one warning
  `class_text_conditional_unfired`). With cautious indirect selection a data test runs only when every model
  it reads is selected. Since slice 3 this includes the amounts: the seeds `concept_map`,
  `field_rule_default` and `action_field`, the view `stg_fx_rate` (over the fixture's rate file), and
  the tables `int_field_read`, `int_field_rule` and `int_field_normalised`. `cmp_amount` is left out,
  as `cmp_row_set` is: it reads production's holdings; `cmp_rate` likewise (slice 4). Last local run
  (slice 5 Task 1, 2026-11-24): `PASS=348 WARN=5 ERROR=0 TOTAL=353` (rate rulings fix round 1: 339; slice 5 Task 1 adds
  the seed `unit_kind` and its tests, the two `unit_kind_*` tests, `int_amount_normalised` and `int_rate_normalised` with
  their field tests; `int_field_normalised` is now a view over them); the models `int_rate_scale` and
  `int_rate_tag_cell` and their tests are selected as `int_*` (slice 4 Task 5: 318). The 5 warnings are the generic unresolved baselines on the fixture's
  deliberate unresolved rate rows (see below). Slice 3 ended at 281. Slice 5 Task 2 (2026-11-24): `PASS=375 WARN=5
  ERROR=0 TOTAL=380` (the seed `correction_field` and its tests, `stg_correction_rule`, `stg_agent_store_drift`, the new
  `stg_correction` column tests and four hand-written readings tests). Slice 5 Task 3 (2026-11-24): `PASS=411 WARN=5
  ERROR=0 TOTAL=416` (the seven correction models, their column tests and unit tests, and the hand-written correction
  tests that read no production file). Step 7 since then: `PASS=43` (six correction unit tests added). Slice 5 Task 6
  (2026-11-25, run in a new empty folder): step 4 `PASS=3`; build `PASS=428 WARN=5 ERROR=0 TOTAL=433` (adds
  `tests/ci_fixture_expected_corrections.sql`; Tasks 4 and 5 brought it to 432); empty run `PASS=2`; step 7 `PASS=45`.
- Step 6: `PASS=2` (the two empty comparison models).
- Step 7: all 32 unit tests (dbt build runs a unit test only when its model is built, so the five on
  `cmp_row_set`, `cmp_excluded_quarter`, `cmp_amount` and `cmp_rate` need this step; the int_* ones run twice) and
  the three drift baselines, whose ceilings 0 are rules, not measurements. All hash the files at build
  time (`stg_wrapper_drift`, `stg_correction_store_drift`). `baseline_production_wrapper_changed`: the fixture's copy record
  (`fixture/wrappers/_source.json`) holds the hash of `fixture/production_wrappers/`, so the check reads
  a real file and finds no change. `baseline_wrapper_copy_changed_since_load`: the fixture's wrapper copy
  against the hash the loader recorded in step 2. `baseline_correction_store_changed_since_load` (slice 7, in place of
  the row-store and agent-store checks of slices 3 and 5): the fixture's `corrections/` folder against the hashes the
  loader recorded in step 2 (`stg_correction_store_drift`). The fixture's corrections were copied once from its old four
  stores with `scripts/corrections_copy.py copy`; the old stores are deleted.
  Since slice 4 the two wrapper checks hash the text with CRLF read as LF. Last local run (rate rulings
  fix round 1, 2026-11-23): `PASS=35 TOTAL=35` (32 unit tests, 3 drift baselines; slice 4 Task 5: 33). Slice 5 Task 1
  (2026-11-24): `PASS=36` (33 unit tests: `int_field_rule_tie_break_unread_mix` added). Slice 5 Task 2: `PASS=37`
  (`baseline_agent_store_changed_since_load` added: the fixture's two agent store folders against the hashes the loader
  recorded in step 2, `stg_agent_store_drift`; rebuilt over an edited copy it fails, 2 rows for one edited and one
  added file).

### The drift views and `dbt test --vars`

The drift checks read views (`stg_wrapper_drift`, `stg_correction_store_drift`) whose file paths are
written into the view when it is built. `dbt test --vars "{wrappers_dir: ...}"` alone does NOT repoint
them: the test reads the view as last built, with the old paths, and can pass on files it never read. To
check other files, rebuild the view with the same vars first (`dbt build --select stg_wrapper_drift
--vars ...`, or `stg_correction_store_drift`). This script builds the views in step 5 with its vars before
step 7 tests them, and a full `dbt.ps1 build` rebuilds them with the project's vars.

### The four expected-values tests

- `tests/ci_fixture_expected_roles.sql`: the role, rule number, cash flag, published flag and scope each
  fixture context must get, the fund rule that must decide six of them, and the filing each quarter must
  select or refuse. A rule change that moves a fixture row fails CI until that list is updated.
- `tests/ci_fixture_expected_amounts.sql` (slice 3): for each fixture position, every amount field that
  is not absent (35 of 108), with its value, currency, action, the rule that converted it and the rule it
  was read under. Every other field must be absent with reason `no_fact`, and every position must have
  its six amount rows. Three rows take something other than the plain dollar default on purpose: c-7's
  principal is in euros, so its dollar value takes the fund rule `to_usd` at the 2026-03-27 rate (four
  days before the report date); c-3's share of net assets 0.1 becomes 10.0 (`fraction_to_percent`);
  c-17's fair value is read under the fund rule `concept_is_fair_value`. Shown to bite: with c-7's
  expected dollar value changed from 194.4 to 194.5, step 5 ends `FAIL 1 ci_fixture_expected_amounts`.
- `tests/ci_fixture_expected_rates.sql` (slice 4): for each fixture position, every rate field
  (`interest_rate`, `interest_rate_cash`, `pik_rate`, `spread`, `maturity_date`) that is not absent with
  reason `no_fact` (19 of 85: 17 positions, 16 in the first fund and 1 in the second, measured slice 5 Task 1; it read 17 of 90 before), with its status, reason, value or date, `rate_kind`, action and the rule
  that converted it. Every position must have its five rate rows. The first fund reads its rate tag as all-in
  and declares a PIK-only coupon reading; the second declares no rate reading. The rows are there on purpose:

  | Position | What it shows | Expected |
  |---|---|---|
  | c-3 | a rate tag and a PIK tag | all-in 9.0 (`all_in`), cash leg 7.0, PIK 2.0; the legs check (`int_field_normalised_rate_legs`) runs on this row |
  | c-7 | a rate tag and a spread | all-in 8.0; spread 5.0 (default `fraction_to_percent`); cash leg 8.0, `cash_equals_all_in` (owner ruling A) |
  | c-24 | a rate tag only | all-in 7.0; cash leg 7.0, `cash_equals_all_in` (owner ruling A) |
  | c-17 | only a PIK tag (12.50 printed) | all-in rate, cash leg and spread unresolved `text_not_read`, kind `unresolved`; PIK rate 12.5 still read |
  | c-25 | a rate tag filed as 7.00 (a percent) in a ratio unit | all-in rate and cash leg unresolved `scale_not_decided`, no value |
  | c-8 | a rate tag in the unit written `xbrli:pure` | all-in 8.0, cash leg 8.0 (`cash_equals_all_in`): unit kinds come from `seeds/unit_kind.csv`, which lists `xbrli:pure` as a ratio (slice 5 Task 1; before, unresolved `unit_not_pure`). None of the five funds writes the prefix |
  | fund 2, c-2 | a rate tag, from a second fund whose wrapper copy declares no rate reading (slice 5 Task 1) | all-in rate and cash leg unresolved `no_rule`, kind `unresolved`, no value |
  | c-4 | a maturity date | 2030-01-01, `as_filed` (`gd_maturity_date`) |

  Shown to bite: with c-3's expected cash leg changed from 7.0 to 7.1, step 5 ends
  `FAIL 1 ci_fixture_expected_rates`.
- `tests/ci_fixture_expected_clearing_events.sql` (slice 7 Part 2 Task 5): the clearing event log views over two fixture batch
  folders under `fixture/runs/` (vars `clearing_events_enabled` true and `clearing_events_dir`): `b-fixture/events.jsonl` (8 lines
  written by `scripts/clearing/events.py`) and `b-broken/events.jsonl` (one good line and one broken line). Expects 8 event rows in
  b-fixture (9 in all), one broken line counted by the view `clearing_event_bad_line`, the `trial_build` summary (2 events, failure rate
  0.5, 120 s waiting) and the two findings summaries. Fails on purpose if the views are off. Because dbt only warns about a test whose
  ref names a missing model and drops it, `ci/run_fixture_build.py` has a must-run guard (`MUST_RUN`, `assert_tests_ran`): the build
  exits 1 unless `ci_fixture_expected_clearing_events` is in the build's run_results with status pass.
- `tests/ci_fixture_expected_corrections.sql` (slice 5 Task 6): the outcome of every fixture correction
  (`int_correction_application`: outcome, reason, step, value after), the two contexts corrections make
  positions (`int_row_corrected`) and the corrected values that show each mechanism (`int_field_corrected`).
  A correction outcome with no expectation fails it too. One correction of each kind is there on purpose:

  | Correction | Store | Expected |
  |---|---|---|
  | c-24 cost 240 (filed 250) | row store by context | `applied`, step `converted` |
  | c-7 cost 200, c-3 cost 990, c-91 cost 100 (each equal to the filed cost) | row stores, add_row | `no_op`, `equal_to_normalised` |
  | c-99 cost (no such context); the second fund's row (no such filing) | row stores | `rejected`, `target_not_found` |
  | c-4 issuer name; the c-19 relabel; the add_row metadata fields | row store, wrapper, add_row | `deferred`, `field_not_held` |
  | c-27 fair value 0: a principal, no fair-value fact (rule 3), a dash printed in the fair-value cell | wrapper `untagged_values` | `applied` at step `filed`; c-27 becomes a position (`correction_supplies_fair_value`) |
  | c-4 principal 500 | wrapper `untagged_values` | `applied` at step `filed`; the dollar principal 500 is derived from it |
  | c-3 PIK rate 3.0 (filed 2.0) | row store by context | `applied` at step `reading_input`; the rate reading runs again: cash leg 6.0 (was 7.0), all-in 9.0 unchanged |
  | the agent rule's position on c-91: an issuer-axis context with a cost only (rule 1) | `agent_investigate_rules` `row_add` | fair value 100, principal 100 USD `applied`; c-91 becomes a position (`correction_adds_row`) |

  Shown to bite: with c-3's expected corrected cash leg changed from 6.0 to 6.1, step 5 ends
  `FAIL 1 ci_fixture_expected_corrections` (2026-11-25).

- `tests/ci_fixture_expected_names.sql` (text slice L task L10): the issuer and instrument of the name positions from
  the label (outcome, rule format, parts, decorations), from the printed page (`int_page_name_cell`), from both
  (`int_text_name_read`: value, source, grade, status), what is held, withheld and found, the constraint failures, the
  agreement counts, the corrected names, and that every model of the chain has rows and every rule kind is in the
  fixture. A row with no expectation fails it too. The cases (fund 1 is `0000000001`, fund 3 `0000000003`):

  | Position | What it shows | Expected |
  |---|---|---|
  | c-31 | a label with no pipe or comma, cut at the last " - " where the tail holds an instrument word; the page cell is cut the same way | issuer Rowan Holdings, instrument Class A units, both sources, agree |
  | c-32 | a comma-form label; the page prints the issuer alone | issuer Pavo Corp from the page; the label's instrument First lien term loan is withheld |
  | c-33 | a pipe label with a row number before an affiliation segment | row number 2, affiliation marker Non-Affiliated Issuer, issuer Quill Corp, instrument Second lien loan |
  | c-34 | the page prints no issuer on the row: carried from the row above (c-33), which has facts | issuer Quill Corp, origin carried |
  | c-35 | a trailing number the page prints as part of the name | row number held (3); the issuer stays Rune CLO 3 |
  | c-36 | a heading row (no facts) directly above a position with no issuer cell | no page issuer, reason carry_from_heading, the heading text kept as refused; issuer Sable Health from the label |
  | c-37 | a cell the rule refuses to cut: the tail ends in a legal form | whole cell is the issuer, refusal tail_is_name, tail held (Common Stock Holdings LLC) |
  | c-38 | a one-name cell printed with a dash: the tail holds no instrument word | whole cell is the issuer, refusal no_instrument_word, tail Birch Partners held; the label's instrument Term loan is withheld beside it |
  | c-40 | the first row of a second schedule prints no issuer; the row above it (first schedule) has an issuer cell and facts | no carry across the boundary (no_issuer_cell); issuer Tau Corp from the label; instrument Bridge loan from the page column |
  | c-41, c-42 | the second schedule has an instrument column; the label spells the instrument another way | c-41 differ case_only, c-42 differ different: the page value is published, the label value is held (N5, one finding) |
  | c-3 | a row of six cells in a table five cells wide: no column is given, so no page issuer | label issuer Acme Corp (source label); the instrument is withheld |
  | c-4 | the fixture's old issuer correction | the read gives Beta LLC, so the correction is `no_op` `reproduced_by_read` |
  | c-19 | the fixture's old relabel | label as filed and as corrected both kept (c-19 is not a position) |
  | fund 2 c-2 | a fund with no label rule and no page rule | the global default reads the whole label as the issuer; the page gives none (no_rule) |
  | fund 3 c-2, c-4 | the head format: industry and brand printed as heading rows, the label runs them together | head cut at the headings: Software, Zephyr, issuer Zephyr Holdings LLC; c-4 carried |
  | fund 3 c-3 | the label's brand is not the printed brand | unparsed `head_brand_not_found`, read whole; page issuer Nimbus Holdings LLC published, label value held (N4), N9 finding |

  Corrections: c-32 issuer, c-36 and c-35 instrument are applied (`ci_fixture_expected_corrections.sql`), the latter two with
  the reasons `instrument_withheld` and `page_rule_gives_no_instrument`. The class `label_text_over_page` is not shown (it
  needs a published position whose page and label differ and a correction equal to the label; none can be reached).
  Shown to bite: with c-31's expected issuer changed to "Rowan Holding", with c-38's expected tail changed, and with the
  expected N9 failures changed from 1 to 0, the test returns one row each (2026-11-28, on the compiled test and the
  fixture database).

The generic baselines on unresolved fields (`baseline_int_field_normalised_unresolved_*`, declared in
`_intermediate.yml`, not files under `tests/baseline_*`) are selected in step 5. Their ceilings are
measured on real data, so here they only warn: on the fixture's deliberate unresolved rows (c-17,
c-25) five of them warn.

**The fixture build's expected warnings are six** (since text slice C task C3 fix round 1; checked 2026-11-30, task C12), one row each:
1. `baseline_int_field_normalised_unresolved_interest_rate_cash_scale_not_decided` (c-25)
2. `baseline_int_field_normalised_unresolved_interest_rate_cash_text_not_read` (c-17)
3. `baseline_int_field_normalised_unresolved_interest_rate_scale_not_decided` (c-25)
4. `baseline_int_field_normalised_unresolved_interest_rate_text_not_read` (c-17)
5. `baseline_int_field_normalised_unresolved_spread_text_not_read` (c-17)
6. `class_text_conditional_unfired` (fund 1's "Class A notes": its rule is conditional on a structured heading the fixture never prints)

A seventh warning, or one of these missing, is a change to read. (Earlier paragraphs that say "5 warnings" describe the state before task C3.)

## The fixture

All invented. Fund cik `0000000001`, namespace `http://fixturefund.example.com/`, and since slice 5 Task 1 a second fund, cik `0000000002`, with one position. Since text slice L task L10 a third fund, cik `0000000003`, with three positions, and eleven more positions (c-31 to c-42) in the first fund's filing. 24 files, about 80 KB.

Text slice L task L10 also changed four printed cells of the first fund's schedule: the issuer cells of c-7, c-8, c-24 and c-25 were the instrument words ("Term loan", "Revolver", "Tranche A", "Tranche B") and are now empty, as a real schedule prints a later line of the same issuer, so the issuer is carried from the row above (c-6, c-23). The first fund's schedule has two kinds of row width on purpose: its rows are five cells wide and c-3's row is six, so c-3 has no column and no page issuer (see the names test).

| File | What |
|---|---|
| `fixture/raw/bdc_xbrl/1/000000000126000011.xml` and `fixture/raw/bdc_html/1/000000000126000011.html` | A 10-Q at 2026-03-31, 26 contexts, one per row-role rule (the expected role is in a comment above each). The inline document places every numeric fact. Since slice 3 it also has a principal in euros (c-7) and a share of net assets written in the unit `pure` without a prefix, as the five funds write it (c-3). Since slice 4: PIK rates on c-3 and c-17, a spread on c-7, c-25's rate filed as a percent; the rate facts are in the unprefixed `pure` unit except c-8's (see the rates test). Since slice 5 Task 6, 28 contexts: c-27 (a principal, no fair-value fact, a dash printed in its fair-value cell) and c-91 (an issuer-axis context with a cost only), both `not_schedule`, made positions by corrections (see the corrections test). |
| `fixture/fx_rates.csv` | Three US-dollar-per-unit quotes in the columns of the rate file production uses: two from 2018-10-01 and EUR on 2026-03-27 for c-7. |
| `fixture/raw/bdc_xbrl/1/000000000126000012.xml` | A cover-only 10-Q/A for the same quarter: skipped by filing selection, its context superseded. |
| `fixture/raw/bdc_xbrl/1/000000000126000001.xml`, `...0002.xml` | Two 10-K originals for 2025-12-31: the quarter is refused (`two_originals_same_quarter`). |
| `fixture/wrappers/0000000001.json` | The wrapper copy: old-style declarations (rate reading, dollar principal by `fred_h10` (slice 3), a legal-entity member, a label suffix, a cash identifier, a procedure the loader lists as not loaded, an untagged value, a relabel) and five `reading_rules` (fair value and term fact from the fund's own concepts, `subtotal_on_fair_value`, two `position_without_term_fact` with label examples, one dated with `fair_value_zero`). Since slice 4 also `pik_only_tag_reading: coupon`, in the copy only (not in the production stand-in). |
| `fixture/wrappers/_source.json`, `fixture/production_wrappers/0000000001.json` | The copy record and the production wrapper the copy stands beside (the record also holds the second fund's). |
| `fixture/corrections/` | Slice 7: the fixture's corrections store, copied once from its four old stores (`scripts/corrections_copy.py copy`, 27 corrections and 2 rules; 23 corrections remain copied, and 3 rows of the store are new warehouse corrections from Tasks 3 and 4): `<cik>.csv` per fund and `_rules.csv`. Content as the old stores had it: rows for the fund and one for the second fund naming a filing that does not exist (rejected, `target_not_found`), the four rows by context of slice 5 Task 6 (c-7 cost no_op, c-99 cost rejected, c-3 PIK rate, c-24 cost applied), and two rules in `_rules.csv`: a `comparative_period_filter` and a `row_exclusion`. Slice 7 Task 3 re-keyed the B2 correction and the fixture no longer holds one. `_production_ids.txt` records the ids at the copy; `_copied_ids.txt` is the frozen list of the copied ids the loader requires. |
| `fixture/scope.json` | `findings_scope.ciks`: the three funds. |
| `fixture/raw/bdc_xbrl/2/000000000226000011.xml`, `fixture/wrappers/0000000002.json`, `fixture/production_wrappers/0000000002.json` | Slice 5 Task 1: a second invented fund (cik `0000000002`), one 10-Q at 2026-03-31 with one position (c-2) that carries a rate tag. Its wrapper copy and production stand-in declare nothing, so no rate reading: the rates test expects the rate unresolved `no_rule`. Its hash is in `fixture/wrappers/_source.json`. Its inline document is `fixture/raw/bdc_html/2/000000000226000011.html`. |
| `fixture/output/` | Column names and types of the holdings file (the columns `stg_holdings` reads) and the header of `fund_financials.csv`. No rows. |
| `fixture/raw/bdc_xbrl/3/000000000326000011.xml`, `fixture/raw/bdc_html/3/000000000326000011.html` | Text slice L task L10: the third fund's 10-Q at 2026-03-31, three positions with the head format of label (industry, brand, company, instrument) and two heading rows (industry, brand) printed above them |
| `fixture/wrappers/0000000003.json`, `fixture/production_wrappers/0000000003.json` | Its wrapper copy (a `label_split` rule with a `head_cut` and a `label_source` rule with an instrument column) and its production stand-in (declares nothing; its hash is in `_source.json`) |
| the first fund's wrapper copy, again | Since task L10 three `label_split` rules (pipe, comma, whole-or-dash with a `cut`) and two `label_source` rules (the main schedule with a `cut` and a carry; a second schedule with an instrument column). The production stand-in is unchanged |

The fixture's bytes are hashed (the drift check, the parser's input hashes), so `.gitattributes` here
turns off line-ending conversion for it.

`warehouse/pytests/fixtures/` was not used: its two files (`mini_inline.html`, `mini_instance.xml`) hold
no investment contexts and cannot reach the role rules.

Why the parser and loader run in the job rather than committing their Parquet output: the inputs are
small, readable text that a reviewer can check, and a change to the parser or loader is exercised on
every run instead of leaving stale committed output to be regenerated by hand.

## What it does not cover

- Every model that reads the pipeline's `data/output/`: the step 1 staging views (other than the
  unit-test inputs, built over empty stand-ins), the marts, `cmp_row_set`, `cmp_excluded_quarter`,
  `cmp_amount` and `cmp_rate`. Their unit tests run; their data tests do not.
- The amount actions the fixture does not use (`reported_in_usd`, `cost_foreign_is_par`,
  `par_tagged_as_units`, `units_tagged_as_par`, `bracketed_unsigned`, `concept_is_cost`) and the rate
  actions it does not reach (`rate_is_cash_leg`, `pik_only_is_margin`, `printed_margin_cash_plus_pik`,
  and the coupon arithmetic of `pik_only_is_coupon`, switched off by `unread_input`): they are covered
  by unit tests only, which run in step 7.
- Every baseline test except the three drift ones (two wrapper, one row store): their ceilings are
  measured on real data. The generic unresolved-field baselines run in step 5 but only warn here.
  Text slice L task L10 moved three tests out of this list: `int_text_name_constraint_n1`, `_n2` and `_n3` (the hard
  name constraints) were `baseline_*` because the invented fund broke N2 (one position had no issuer); the first fund's
  page rule now reads that position, so they are plain tests and run in step 5. Two tests of the slice stay
  `baseline_*` because the fixture breaks them on purpose: `baseline_int_page_name_rule_covers_signature` and
  `baseline_int_text_name_worklist_no_table_without_source` list a table signature with a published position and no
  `label_source` rule, and the second fund's table has none, so that the case "no page rule, the label is read" is
  tested (`ci_fixture_expected_names.sql`, fund 2 c-2). The other `baseline_*` tests of the slice have ceilings measured
  on the five funds' data (59 refused cuts, 189 unparsed Apollo labels, and so on).
- `cmp_name` (text slice L task L9): it reads production's holdings, so it is not built here, as `cmp_rate`; its two unit
  tests run in step 7. Rate finding ids across two builds (step 8): no rate text rule in the fixture.
- `cmp_class` (text slice C task C11): it reads `fact_observation`, so it is not built here; its unit test `cmp_class_causes` (every input
  given as SQL) runs in step 7. The seed `cmp_class_cause_value` and its test `cmp_class_cause_value_valid` are built (seeds only). C11 run
  (2026-11-30, new empty folder): build `PASS=1219 WARN=6 ERROR=0 TOTAL=1225`, step 7 `PASS=121`, step 8 `PASS=74`, finding ids identical.
- `cmp_industry` (text slice I task I7): it reads production's holdings, so it is not built here; its unit test `cmp_industry_causes`
  (every input given as SQL) runs in step 7. I7 final run (fix round 1, 2026-12-07, new empty folder, after task I8): build `PASS=1597 WARN=6 ERROR=0 TOTAL=1603`, step 7
  `PASS=159`, step 8 `PASS=119`, finding ids identical (the first I7 run gave 1591/6/0/1597, step 7 `PASS=158`).
- Real filings. A fixture of 42 contexts in the first fund (39 in the 10-Q since text slice L task L10, 28 before; one
  in each of the other three filings, as in the table below) shows the rules run and give the stated roles on invented
  rows, and that the amounts come out as stated; it says nothing about whether they are right on any
  fund's filings. A passing fixture build is not a statement that the data is correct.
- The `.ps1` wrappers (`dbt.ps1`, `parse.ps1`, `load_readings.ps1`): the script calls Python and dbt
  directly so the same command runs on Linux.

## When it fails

- A model or rule change moved a fixture row, amount or rate: read the failing rows of
  `ci_fixture_expected_roles`, `ci_fixture_expected_amounts`, `ci_fixture_expected_rates` or
  `ci_fixture_expected_corrections` (stored in the work folder's
  `ci.duckdb`, schema `main_dbt_test__audit`). If the move is intended, change the expectation in the
  test and say why in the commit.
- A new `int_*` model is selected automatically. A new data test on it runs when every model it reads
  is selected.
- A new staging view that reads `data/output/` is not selected; a new model that reads one and sits in
  `models/intermediate/` under another name than `int_*` is not selected either.

Text slice C task C4 fix round 1 (2026-11-29, new empty folder): label fallback (c-3 takes its label's loan and first_lien, label_only)
and corrected instrument texts (c-35 and c-36 read from the corrected cell, read_by corrected_text) on the fixture; fixture ceilings
updated (fund 1: 12 positions with no category, no_value category 10, lien 7, type 14). Build `PASS=1122 WARN=6 ERROR=0 TOTAL=1128`,
step 7 `PASS=113`, step 8 `PASS=71`, two name finding ids and one class finding id identical.

Text slice C task C12 (2026-11-30): the class cases of the fixture, checked one by one, and where each is exercised.

| Case | Where | Checked by |
|---|---|---|
| A class heading giving category and lien | fund 3, heading Zephyr over c-2, c-3, c-4 | `ci_fixture_expected_class` (c-2 lien agree, c-4 category and lien from the heading) |
| A cell that refines a generic heading | fund 3 c-2, c-3 (cell loan under debt_unspecified) | same, status `refined` |
| A cell that differs from its heading (held row and finding) | fund 3 c-2, c-3 type (term_loan against revolver) | same; one finding with two positions |
| A superseded section heading | fund 3 c-2, c-3, c-4: the farther heading Software (ADDED in C12: a fixture rule gives it equity_unspecified) | same; held `superseded_section_heading`, one finding with three positions; ceiling `class_held_max` |
| An unmapped instrument text | fund 3 "First Lien Secured Debt - Revolver" | `class_text_unmapped_fund_ceiling` (fixture ceiling 1) |
| A conditional rule that fires | NOT exercised: no structured heading is printed (fund 1's conditional "Class A notes" never fires: the sixth warning). Unit tests `class_text_rule_fires_cases`, `int_text_class_read_cases` |
| A label fallback (`label_only`) | fund 1 c-3, c-21 and others | `ci_fixture_expected_class` (c-3) |
| A label that contradicts the page (held) | NOT exercised: it needs a vocabulary line that is wrong on purpose and a dead-rule ceiling. Unit test `int_text_class_read_cases` |
| A cash row | fund 1 c-10 | `ci_fixture_expected_class` |
| A position read after corrections | fund 1 c-27 (`corrected_page`), c-36 (`corrected_text`) | same |
| An issuer kind stated by the page | fund 3 c-2, c-3, c-4 (ADDED in C12: Zephyr states issuer_kind fund_vehicle) | same (`int_class_position.issuer_kind_from` page) |
| A class constraint failing | fund 1 c-21 (K1), c-31 (K4) | same; two constraint findings |
| A candidate of task C9, not applied | fund 1 c-31 (R1d) | same (`int_field_classed` reason candidate_not_signed) |
| A class correction reproduced, and one applied | fund 1 c-31 asset_category EQUITY_COMMON (no_op reproduced_by_read); fund 1 c-3 instrument_type Revolver (applied, class_basis_label_only); both ADDED in C12 to `fixture/row_corrections_by_context.csv` | `ci_fixture_expected_corrections`, `ci_fixture_expected_class` |
| An after-corrections position whose class differs from the read | fund 1 c-3 instrument_type (Revolver against the read's Term Loan) | `ci_fixture_expected_class` (exactly one row differs) |

What moved: c-2, c-3 and c-4's category rows now hold the superseded heading (their expected `held_summary` changed from empty); the fixture
has two class findings (was one), so step 8 compares two class finding ids. Step 8 compares name, class and constraint finding ids across two
builds. Task C12 also removed five duplicate column tests (four on `int_class_text_rule`, one on `int_class_value_candidate`), so the
build has five nodes fewer. Run on the final tree (new empty folder): build `PASS=1214 WARN=6 ERROR=0 TOTAL=1220` (was 1219/6/0/1225),
step 7 `PASS=121`, step 8 `PASS=74`, name, class and constraint finding ids identical across two builds (2, 2, 2). The six warnings are the
six named above.

### Totals slice T3 (printed total rows)

The fixture gains one context, c-43: a class subtotal with no identifier (one member on the class axis, a cost of 61 and a
fair value of 60), printed on a row whose first non-empty cell is its cost, so it is the unlabelled subtotal of
`int_page_total_row` (aggregate by rule 10; `ci_fixture_expected_roles` lists it). The fixture already had a labelled total
(c-5 "Total investments"), the cash bucket (c-11) and printed rows on unresolved contexts (c-19, c-22, c-26 "Total Rho
Corp"). `tests/ci_fixture_expected_total_rows.sql` states each fixture total row (label kind, status, printed fair value)
and the three findings. Step 8 also compares the ids of `int_page_total_row_finding` across two builds (3 ids). Run in a
new empty folder (2026-11-30): build `PASS=1262 WARN=6 ERROR=0 TOTAL=1268` (was 1242/6/0/1248), step 7 `PASS=128`, step 8
`PASS=85`, name, class, constraint and total row finding ids identical (2, 2, 2, 3).

Fix round 1 (controller ruling 14): the JV positions c-14 and c-15 move to their own table `schedule_jv` (a schedule of
their own, unpublished positions only), and two legal-entity totals are added: c-44 in the fund schedule (a
`context_not_aggregate` finding, the false positive of the JV-schedule rule) and c-45 in `schedule_jv`
(`entity_schedule_total`). `ci_fixture_expected_roles` gains both; `ci_fixture_expected_total_rows` gains both rows and
checks the four findings by status and key. Run in a new empty folder: build `PASS=1263 WARN=6 ERROR=0 TOTAL=1269`, step 7
`PASS=128`, step 8 `PASS=85`, total row finding ids identical (4).

Totals slice T4 (2026-11-30): total rows close sections in the heading model. The fixture's label rows that carry an aggregate
fact above positions ("Gamma Holdings", "Theta Group", "Cash and cash equivalents") are now headings (`heading_with_facts`), so
fund 1 gets a `states_no_class` heading rule for "Cash and cash equivalents" (a class screen word). Run in a new empty folder:
build `PASS=1277 WARN=6 ERROR=0 TOTAL=1283`, step 7 `PASS=131`, step 8 `PASS=87`, finding ids identical (names 2, class 2,
class constraints 2, total rows 4).

Totals slice T6 (2026-11-30): block reconciliation. The fixture gains one context, c-46, an industry subtotal printed as
"Total Healthcare" below the heading Healthcare and its three positions (30 + 20 + 10 = 60): a block that ties
(`ci_fixture_expected_roles` and `ci_fixture_expected_total_rows` list it). The fixture already had a miss (c-5 "Total
investments", -1,010) and blocks with no membership (c-6 and c-23, one layout; c-43, another). `tests/ci_fixture_expected_blocks.sql`
states each block's status and difference and the three findings. The build also selects `stg_totals_holdout` (it reads the
holdout record in `scripts/totals/`; no fixture filing is in it). Step 8 also compares the ids of `int_block_finding` across
two builds. Run in a new empty folder: build `PASS=1337 WARN=6 ERROR=0 TOTAL=1343`, step 7 `PASS=135`, step 8 `PASS=110`
(the second build now builds the block models and their parents), finding ids identical (names 2, class 2, class
constraints 2, total rows 4, blocks 3). Fix round 1 (block ids by schedule identity, status partial, hint
equals_row_in_block; the fixture's blocks are unchanged): build `PASS=1342 WARN=6 ERROR=0 TOTAL=1348`, step 7 `PASS=135`,
step 8 `PASS=110`, finding ids identical (2, 2, 2, 4, 3).

Totals slice T7 (2026-11-30): seeded errors. The fixture gains one context, c-47, an industry subtotal printed as "Total
Technology" below a new heading row "Technology" over c-31 to c-35 (80 + 70 + 60 + 50 + 40 = 300): a block that ties, of the
same level as c-46, so a row can be moved between two blocks (`ci_fixture_expected_roles`, `ci_fixture_expected_total_rows` and
`ci_fixture_expected_blocks` list it). The untouched fixture gives no new block finding (still 3). The script passes the
fixture's own seeded errors (`fixture/totals_seeded_errors.csv`, `fixture/totals_seeded_errors_expected.csv`, vars
`totals_seeded_error_file` and `totals_seeded_error_expected_file`) and selects `stg_totals_seeded_error` and
`stg_totals_seeded_error_expected`. `int_block_seeded_trial` applies each alone to a copy; `int_block_seeded_trial_as_expected`
(error) checks them:

| Case | What | Expected (and found) |
|---|---|---|
| f-drop | c-38 (10) dropped from Total Healthcare (c-46) | c-46 not_tied -10, equals_row_in_block |
| f-duplicate | c-35 (40) counted twice in Total Technology (c-47) | c-47 not_tied +40, equals_one_member |
| f-change | c-31's fair value 80 plus 2 | c-47 not_tied +2, rounding_1_2_units; c-5 (already -1,010) -1,008, none |
| f-move | c-32 (70) from c-47 to c-46 | c-47 -70, equals_row_in_block and neighbour_offsets; c-46 +70, equals_one_member and neighbour_offsets |

`int_block_seeded_trial_coverage` (at least 20 cases, three funds, four of each kind) is off in the fixture. Run in a new empty
folder: build `PASS=1358 WARN=6 ERROR=0 TOTAL=1364` (from 1342 / 6 / 0 / 1348: the two staging models, the trial, their
column tests and four hand-written tests), step 7 `PASS=136` (the unit test `int_block_seeded_trial_cases`), step 8 `PASS=110`,
finding ids identical (2, 2, 2, 4, 3).

### Totals slice T8 (the ledger)

The build also selects `path:models/ledger` and the graph test `ledger_finding_models_listed`. The script passes the
fixture's own decisions store (vars `ledger_decisions_dir`, `ledger_hashes_file`: `fixture/ledger/decisions/` and
`fixture/ledger/decision_hashes.txt`), 7 decisions written by `fixture/ledger/make_fixture_store.py` through the record
script's validation and append (one of each kind, a reopened disposition and two orphans, which the record script's
command line refuses by design). `tests/ci_fixture_expected_ledger.sql` states the state of all 15 fixture finding ids (1
proposed, 1 disposed, 1 reopened, 1 check_repair_requested, 1 fix_recorded, 1 resolved: fixed, 1 not_produced:
id_changed candidate, 8 open).
Run in a new empty folder (2026-11-30): build `PASS=1396 WARN=6 ERROR=0 TOTAL=1402`, step 7 `PASS=138`, step 8 `PASS=110`,
finding ids identical (2, 2, 2, 4, 3).

Final fix wave (2026-12-01): the printed-total-row finding ids now hold the schedule identity instead of the table ordinal,
so the fixture's 4 total-row ids changed (same rows, same seen). `make_fixture_store.py` names the new ids and the store
was written again; `tests/ci_fixture_expected_ledger.sql` states them. States unchanged. Run in a new empty folder: build
`PASS=1396 WARN=6 ERROR=0 TOTAL=1402`, step 7 `PASS=139`, step 8 `PASS=110`, finding ids identical (2, 2, 2, 4, 3).

Read-layer defects (2026-12-01, new empty folder): build `PASS=1408 WARN=6 ERROR=0 TOTAL=1414` (12 more nodes: the models
`int_page_trailing_table` and `int_role_fund_aggregate`, their tests, the unit tests `int_page_trailing_table_cases`,
`int_role_scope_by_label`, `int_role_fund_aggregate_selectors`, and test `fund_rule_aggregate_one_match`), step 7 `PASS=142`,
step 8 `PASS=112`, finding ids identical (2, 2, 2, 4, 3). The fixture wrappers carry no `set_scope_by_label` or
`aggregate_without_term_fact` rule, so both run on unit tests only here.

Text slice I task I5b (2026-12-07, new empty folder): the fixture gains a small company cache (`fixture/output/company_gics_cache.csv`,
copied into the work folder's `output/` like `fund_financials.csv`): Pavo (hit, same sector as its text), Quill (hit, 2 positions,
a sector that differs from its text: the one differing pair), Rowan ('Other': not_gics), Sable Health (a row copied from a printed
industry), and 'quill, the other' (a longer key matched by nothing). `stg_company_gics` and test `company_name_key_cases` are in the
build selection; `tests/ci_fixture_expected_company_gics.sql` checks the statuses and the differ listing; fixture var
`company_gics_no_cache_entry_max` {fund 1: 21, fund 2: 1, fund 3: 3}. Build `PASS=1574 WARN=6 ERROR=0 TOTAL=1580`, step 7 `PASS=155`,
step 8 `PASS=114`, finding ids identical (2, 2, 2, 4, 3, 3).

Text slice I task I6 (2026-12-07, new empty folder): the fixture's row store by context gains two industry corrections
(`extracted_industry`): c-31 'technology (Continued)' under the printed Technology (page key equal: `no_op reproduced_by_read`)
and c-36 'Health Care Services' under the printed Healthcare (`no_op held_for_owner`, owner answer 5: listed, not applied).
`tests/ci_fixture_expected_corrections.sql` states both; `int_industry_corrected_equals_read` checks that neither changes the
industry. Build `PASS=1591 WARN=6 ERROR=0 TOTAL=1597`, step 7 `PASS=157`, step 8 `PASS=119`, finding ids identical (2, 2, 2, 4, 3, 3).

Text slice I task I8 (2026-12-07, new empty folder): the marts are still not built here. The industry shares are computed in
`int_industry_fund_period_share` (an int_ model, so built here); `tests/ci_fixture_expected_industry_shares.sql` states the fixture's
three funds (fund 1: 3,270 absolute fair value, printed 1,430, checked 360 all by label, text sector 300, company sector 210; fund 2:
300, nothing; fund 3: 450, printed 450, none checked) and `int_industry_fund_period_share_reconciles` recounts them; unit test
`int_industry_fund_period_share_cases`. Build `PASS=1597 WARN=6 ERROR=0 TOTAL=1603`, step 7 `PASS=159`, step 8 `PASS=119`, finding ids identical (2, 2, 2, 4, 3, 3).

Text slice I task I9 (2026-12-07, new empty folder): the industry cases of the plan, each checked by `tests/ci_fixture_expected_industry.sql`
(one expectation per published position, per industry block, per held row and finding; a row with no expectation fails it too).

| Case | Where | Expected |
|---|---|---|
| An industry heading read as the industry | fund 1 c-31 to c-35 under Technology, c-36 and c-37 under Healthcare | industry_text as printed, source heading, fill `printed` |
| A "(continued)" repeat | fund 1 c-38: a new heading row "Healthcare (continued)" printed inside the Healthcare section, same table (not a page break) | `int_position_heading` gives the repeat row; industry_text Healthcare; Total Healthcare still ties over c-36 to c-38 |
| A non-industry section | fund 1 c-10, c-12, c-13 under "Cash and cash equivalents": a new not_industry entry (kind cash) in fund 1's `industry_heading` rule | no industry_text, status not_industry; no issuer of theirs sits under an industry, so industry_filled stays empty, reason no_issuer_under_an_industry |
| A tied block named the same | fund 1 "Total Healthcare" (c-46), "Total Technology" (c-47) | named_same by member_string (the members name the industry too; route order since 2026-12-08, label before); the 8 positions graded checked, route member_string |
| A tied block that names another industry | fund 3: a new context c-48 "Total Software" (member us-gaap:SoftwareSectorMember, 450 = 200 + 100 + 150) | it ties, but the fund's rule reads level 0, the brand "Zephyr": names_another, 3 held rows (tied_block_names_another_industry), one finding |
| An unmapped industry text | fund 1 Gamma Holdings, Theta Group, Healthcare (13 positions); fund 3 Zephyr (3) | gics_status unmapped; the count equals the fixture ceiling `industry_gics_unmapped_max` |

What moved: fund 1's fixture ceilings `industry_text_missing_max` and `industry_filled_missing_max` 5 -> 8 and `industry_gics_unmapped_max`
16 -> 13 (the three cash positions); `ci_fixture_expected_industry_shares` fund 1 printed and filled 1,430 -> 1,340; fund 3's row coverage
finding (a04a094a73634351) is no longer produced, because Total Software ties over all its positions, and the industry finding
2103e0bd151aab7f is new (`ci_fixture_expected_ledger`). Step 8 also builds `+int_industry_finding` and compares its ids. Shown to
bite: with c-38's expected grade, c-48's expected check status and fund 1's unmapped count each changed, the compiled test returns
three rows on the fixture database (2026-12-07). Run: build `PASS=1598 WARN=6 ERROR=0 TOTAL=1604` (the six expected warnings), step 7
`PASS=159`, step 8 `PASS=126`, finding ids identical across two builds (names 2, class 2, class constraints 2, total rows 4, blocks 3,
row coverage 2, industry 1). The fixture now has 2 row coverage finding ids, not 3.

### Slice 6 check findings (2026-12-15)

Step 8 compares the ids of every ledger finding source across two builds; a source with no fixture row compared two empty lists.
The fixture now gives seven of them a row (each stated in `tests/ci_fixture_expected_ledger.sql`):

| Source | Fixture change |
|---|---|
| `int_rate_bound_finding` | fund 1 c-17's PIK rate 42.50 (was 12.50; xml f-51 and its printed cell), above the bound 40 |
| `int_negative_value_finding` | fund 1 c-38's principal -11 (was 11; f-74, printed with `sign="-"`): two findings, principal and dollar principal |
| `int_value_ratio_finding` | fund 1 c-40's principal 950 (was 91; f-76) against a fair value of 90 (X06, no unfunded word or status) |
| `int_past_maturity_accruing_finding` | fund 1 c-4's maturity 2025-06-30 (was 2030-01-01; t-1, not printed); c-4 reads accruing |
| `int_foreign_unit_finding` | fund 2 c-2's cost filed in a new unit `eur` with no foreign-unit rule; the cost and its currency also become two unexplained unresolved values (`int_unresolved_value_finding`, 22 -> 24 ids; the 22 earlier ids unchanged) |
| `int_reference_rate_unread_finding` | fund 2's page gains a "Ref. Rate" column printing "Kappa (Q)", and its wrapper copy (not the production stand-in) a `reference_rate_columns` entry; no rule maps the code |
| `int_side_observation_finding` | the fixture's own store `fixture/ledger/side_observations.jsonl` and hash list, written by `fixture/ledger/make_side_observation_store.py` through the record script's validation (one observation to confirm, one raised and rejected) |

`ci_fixture_expected_amounts.sql` (c-38, c-40) and `ci_fixture_expected_rates.sql` (c-4, c-17) were updated for the moved values.
Left at zero, and why:
- `int_rate_legs_finding`: the reading derives the cash leg from the all-in and PIK rates, or leaves the legs unresolved when they
  do not add (macro rate_reading), and corrections rerun the same reading; the fixture cannot reach a final row whose legs do not add.
- `int_page_tag_differs_finding`: needs an accepted rate text rule (printed rate cells, a column legend, a reference-rate series) or
  the proposed-rule seeds, which name real funds' column units; neither is a modest fixture change.
- `int_concept_set_changed_finding`, `int_industry_fill_other_filing_finding`: need a second report date (or filing) with published
  positions for one fund, which would move every per-fund ceiling and expected-values test of that fund.
