# Handoff: data-model redesign in `warehouse/`

**Current state: for the text work read "State after text slices A and P (2026-11-26)" at the end; for the spine read "RESUME HERE" and "State after slice 5 (corrections), 2026-11-25". The sections before them are history.**

Written 2026-11-18 at the end of the session that built steps 1 and 2. Read this first, then the documents it points to.

## State

- **Nothing is committed.** Branch `ensemble-fp-experiment`. The whole of `warehouse/` is untracked. `docs/agent_changelog.md` is modified: it holds two entries from this work (step 1 marts, step 2 filed layer) and uncommitted entries from other agents.
- No process and no subagent was left running (checked at shutdown).
- The rest of the repository was not changed by this work: `data/output`, `frontend/public/data`, `pipeline`, `scripts`, `tests`.

## What is built

| Step | What | Where |
|---|---|---|
| 1 | dbt marts over today's pipeline outputs, five v0.5 funds, position level only | `models/staging/`, `models/marts/`; spec `docs/design.md`, columns `docs/marts_columns.md`, baseline `docs/baseline_2026-11-18.md` |
| 2 | Parse-once filed layer: each cached filing parsed into nine Parquet tables | parser `filed_parser/` (version 3), output `data/filed/` (git-ignored), views `models/staging/filed/`; spec `docs/filed_layer.md`, baseline `docs/baseline_filed_2026-11-18.md` |

Step 3, the middle layer (source rows with a role, observations, corrections), is **not started and not requested**. It is the first step that needs per-filer judgement. Agree the design with the owner before building.

## How to run

All from the repository root, in PowerShell.

- `.\warehouse\dbt.ps1 build` : last result `PASS=162 WARN=11 ERROR=0 TOTAL=173`. The 11 warnings are baseline tests: they warn above zero and fail above the ceiling in `dbt_project.yml` (`baseline_max`).
- `.\warehouse\parse.ps1` : parses filings not yet parsed. `--verify` re-parses and compares hashes (last result 86 of 86, about 5 minutes). `--reparse` overwrites. One run at a time: two runs interfere.
- `.\warehouse\.venv\Scripts\python.exe -m pytest -c warehouse\pytest.ini warehouse\pytests -q` : 67 parser tests.
- Python is `warehouse\.venv` only. Never `pip install` into the shared `python` on PATH.

Passing tests show the layers are consistent and repeatable. They do not show the data is correct.

## Owner decisions waiting

1. DONE 2026-11-19: `warehouse/` committed (8be2e525).
2. DONE 2026-11-19: cash rows tagged (`is_cash`), reconciliation on the filed basis; `published_equals_filed` 11 to 0. Build now PASS=166 WARN=10 ERROR=0.
3. Whether to start the middle layer, and its design.
4. Whether the findings ledger moves onto dbt. Discussed, no decision.

## Not examined

- 46 holdings rows whose fair value matches no filed fact on their context (Apollo 44, Ares 2).
- 12 parsed filings with no holdings rows.
- 55 groups of contexts in one filing with identical members and period (BCRED 30, Ares 13, HPS 9, Apollo 3).
- 320 of the 896 position facts that sit in no printed table row.
- Whether a fact sits in the right cell: checked on two whole filings (BCRED, Ares), not all 86.
- Row spans: checked on a test fixture only.

## Rulings made without the owner

Listed with the cost of each in `docs/filed_layer.md` section 7 and in the step 2 ledger. The owner said they were reviewing in parallel and has not yet confirmed them.

## Parked minor defects (step 2 ledger has all fourteen)

- Two parse runs at once interfere (shared staging folder is swept at start).
- A missing table file whose manifest count is 0 goes unnoticed.
- The content hash does not distinguish a null from the literal text `\N`, and does not escape its separators.
- The fallback HTML parser is tested on a fixture only; no real filing used it.

## Where the detail is

- Ledgers, task reports and reviews: `.superpowers/sdd/2026-11-18-step1-marts-plan/` and `.superpowers/sdd/2026-11-18-step2-filed-layer-plan/` (`progress.md` first). Git-ignored.
- Agreed model and every owner decision: `scratch/2026-11-18_data_model/models.md` and `design.md` (scratch is disposable; `docs/design.md` here is the kept copy of the design).
- Diagnostic scripts left by agents: `warehouse/scripts/` (`diag_*`, `finalreview_*`, `fixround_query.py`, `measure_inline.py`, `count_concept.py`). Safe to delete; `make_manager_brand_seed.py` builds a seed and should stay.

## Standing rules that bit during this work

- No inline Python (`python -`, `python -c`). Two subagents sent a bare `python -` by mistake and had to be stopped. Say it explicitly in every dispatch.
- Subagents on Sonnet or Opus only.
- The owner is learning dbt: explain dbt terms in plain words.

## State after slice 2, 2026-11-19 (supersedes the State and step 3 lines above)

Passing tests and agreement with production show the layers are consistent and agree with the old
pipeline where stated. They do not show the data is correct.

### What is built

| Piece | What | Commits |
|---|---|---|
| Steps 1 and 2 | marts over today's outputs; the parse-once filed layer | 8be2e525, cash 9cb9bb44 |
| Spine spec | `docs/intermediate_spine.md`, owner decisions D1 to D15 | 4c02761e, 8de13bc0, 6e05d33c |
| Slice 1 | readings loader and rule table (`readings_loader/`, `load_readings.ps1`) | 7d32cc7a |
| Slice 2 | filing selection, row roles, comparison with production's row set; fund rules in the wrapper copies; CI fixture build | ff36e0c8 to 0292db6f, then the Task 4 commit that adds `ci/` |

Slice 2 models (`models/intermediate/`): `int_context_feature`, `int_filing_candidate`,
`int_filing_selected`, `int_role_structure` (rules 0 to 3), `int_role_text` (4, 5), `int_role_subtotal`
(6), `int_role_scope` (7), `int_role_fund_position` (fund rule releases), `int_source_row` (the role of
every context), `cmp_row_set` and `cmp_excluded_quarter` (the comparison). Plan
`docs/2026-11-19-slice2-row-roles-plan.md`; counts and causes `docs/baseline_roles_2026-11-19.md`; the
133 rows released by fund rules `docs/owner_review_rows_2026-11-19.csv`; ledger and task reports
`.superpowers/sdd/2026-11-19-slice2-row-roles-plan/` (git-ignored).

Where rules live (D10): fund rules in the new pipeline's wrapper copies `warehouse/wrappers/<cik>.json`
(taken byte for byte from `data/overrides/bdc_xbrl_wrappers/`; production's wrappers and schema
unchanged; `baseline_production_wrapper_changed` fails the build when a production wrapper changes);
general rules in `seeds/role_pattern.csv`. The seed `filer_concept.csv` and the sidecar idea are gone.

Pushed 2026-11-22 at ab299286. First CI run (45015590307): the `warehouse` job PASSED. The other two
jobs failed for reasons outside `warehouse/`, both failing since before this work: `frontend-build`
(`npm ci`: package-lock.json out of sync, missing react-is@16.13.1) and `python-tests` (collection
errors: `scripts.build_jev_bundles` not in the repo, `psutil` not installed in CI). Not fixed.

Slice 3 plan: `docs/2026-11-22-slice3-amounts-plan.md` (written 2026-11-22, not started, uncommitted).

### How to run

From the repository root, in PowerShell.

- `.\warehouse\parse.ps1` then `.\warehouse\load_readings.ps1` then `.\warehouse\dbt.ps1 build`. Last
  result (final fix wave) `PASS=319 WARN=19 ERROR=0 TOTAL=338`. The 19 warnings are baseline tests above
  zero and within their ceilings. A wrapper copy edited after the last load fails the build until
  `load_readings.ps1` is run again.
- `.\warehouse\.venv\Scripts\python.exe -m pytest -c warehouse\pytest.ini warehouse\pytests -q`: 141.
- `.\warehouse\.venv\Scripts\python.exe warehouse\ci\run_fixture_build.py --work <empty folder>`: the CI
  fixture build (`ci/README.md`). Last result: build `PASS=176 WARN=0 ERROR=0 TOTAL=176`, unit-test and
  wrapper drift step `PASS=15 TOTAL=15`.

### Counts (all parsed filings of the five funds, 288,935 contexts)

| Role | Contexts | Ares | BCRED | Blue Owl | Apollo | HPS |
|---|---:|---:|---:|---:|---:|---:|
| not_schedule | 127,434 | 29,399 | 35,850 | 21,152 | 22,652 | 18,381 |
| comparative | 84,732 | 27,200 | 27,702 | 11,583 | 8,688 | 9,559 |
| position | 74,495 (63,725 published) | 21,191 | 24,734 | 11,943 | 8,034 | 8,593 |
| aggregate | 1,766 | 404 | 47 | 62 | 1,253 | 0 |
| unresolved | 470 (ceiling 470) | 190 | 2 | 116 | 162 | 0 |
| superseded | 38 | 12 | 4 | 0 | 16 | 6 |

Comparison, published basis, compared quarters (key: accession and context):

| Fund | Both | New only | Production only |
|---|---:|---:|---:|
| Ares | 19,767 | 2 | 12 |
| BCRED | 15,499 | 32 | 0 |
| Blue Owl | 9,719 | 1 | 0 |
| Apollo | 7,248 | 0 | 50 |
| HPS | 8,442 | 0 | 0 |
| Total | 60,675 | 35 | 62 |

Unpublished basis (JV schedules): both 10,740, new only 30 (BCRED cash), production only 0.

Causes of one-sided rows, published / unpublished: needs_correction 52 / 0 (values printed, not tagged;
corrections are not applied yet); needs_store_not_loaded 12 / 0 (Ares rows production adds from an
agent store, 8; an Ares rate-only context pair, 4); convention 31 / 30 (cash kept here, dropped by
production, D13); not_yet_explained 2 / 0 (BCRED Box Co-Invest c-1259; Blue Owl LSI Financing c-1013);
new_wrong, owner_review, old_wrong 0. Each has its own ceiling.

Left out of the comparison (production has no rows, D13): Ares, Blue Owl and Apollo at 2026-09-30
(pinned in `cmp_excluded_quarters_pinned`). Filing selection: 74 of 79 fund-quarters select the same
accession as production; differs 0. The other 5: the three 2026-09-30 filings above, which production
has no rows for, and two quarters refused with `no_candidate_with_position_facts` (BCRED 2022-06-30,
HPS 2022-12-31), where production has no rows either (`scripts/slice2/q_ff_f9_selection.sql`).

Final fix wave: no role, cash flag or comparison row moved (F2, F5, F7). The cash convention's detail
now names its source: `cash_published_d7_seed_pattern` 31 / 28, `cash_published_d7_fund_rule` 0 / 2.
Wrapper drift is checked at build time in SQL for both the production wrappers and the copies (F1).

### Owner decisions still open

1. Whether unfunded-commitment lines (Blue Owl; HPS JV) and zero-value lines (34 Ares undrawn revolvers,
   7 equity lines) belong in the position set at all (D11, D15; after reproduction).
2. What the fair value on HPS's JV commitment lines is (about 1 pct of the commitment; not established).
3. Apollo rollups the subtotal rule removes whose cost differs from the rows beneath by more than 10 pct
   (Chemicals Heubach, Media Material+): an untagged position may sit beneath.
4. The two not_yet_explained rows (c-1259, c-1013): why production omits them was not established.
5. Whether the findings ledger moves onto dbt (from step 1; no decision).
6. DONE 2026-11-22: branch pushed to `origin/ensemble-fp-experiment` at ab299286 (owner's go). Items 1
   to 4 stay deferred until after reproduction; item 5 deferred (owner agreed 2026-11-22).

### Controller rulings: CONFIRMED by the owner 2026-11-22

All rulings below were confirmed by the owner in session on 2026-11-22 ("push and confirm rulings").
From the slice 2 ledger and the baseline document.

- The global rule 7 branch: a member on the us-gaap subsidiary or equity-method investee axis sets the
  scope (moves 1,416 Blue Owl rows to the JV basis; both sides agree on them).
- Cause `owner_review` added to the closed list (now 0 rows).
- Rule fixes after the comparison: InvestmentOwnedBalancePercentOfShares as a term fact; rule 8 allows
  the affiliation axis beside the cash axis; wider money-market patterns.
- Ares ownership percent in its own namespace read as a term fact, and Apollo's fair value after cash
  equivalents read as fair value (fund rules in the wrapper copies).
- Ceilings may be set to measured counts where every added row is explained.
- Blue Owl c-1013 stays not_yet_explained (ceiling 2) with detail relabel_loaded; its relabel is in the
  copy only, not in production's wrapper, so production still lacks it.
- The Apollo subtotal rule keeps all 140 rollups, including the 20 whose cost cannot be compared.
- A changed production wrapper fails the build (ceiling 0), rather than warning.
- The Blue Owl Insight CP blocker rule is bounded to 2023-03-31 and is a correction to make in slice 5.
- Task 4: the CI job runs the parser and loader on a committed text fixture rather than committing their
  Parquet output; the comparison models and every baseline test except the wrapper-drift one are left
  out of the CI build (`ci/README.md`).

### Deferred (minor, from the ledger)

- Filing selection: the spec does not name the rule "schedule dated after the period end"; of the
  refusal reasons, only two_originals_same_quarter is exercised by a fixture (the CI fixture).
- Row roles: aggregates inside a JV schedule get scope `fund`; a nil-only fair value context is
  unresolved rather than not_schedule (0 cases); a real company whose label starts with "Total" is
  unresolved; the money-market pattern misses two words between "money market" and "fund" (plurals
  and the hyphen were added in the final fix wave); 39
  Blue Owl "Total ... Commitments" lines are unresolved rather than aggregate (not published either way).
- Unit-test gaps: int_source_row lacks cases for rule 6 with a term fact, rule 5 aggregates and rules 1 to
  3; rules 5 and 6 aggregates and a cash row with a matching fund rule; the two-rule test bites only on
  BCRED and Ares pairs. Cause rules: the catch-all unit test and, since the final fix wave,
  `cmp_row_set_early_causes`.
- Rule table: the loader accepts regular expressions RE2 refuses (atomic groups, possessive
  quantifiers); the overlap test compares namespace patterns by string equality and covers three
  actions; the cost-gap query hard-codes 10 pct.
- Comparison: wrapper dispatch sections were not read.

### Next: slice 3, amounts

Fair value, cost, principal (and its unit), shares, and share of net assets, for every position row:
read from the tagged facts (`int_field_read`), converted by the actions in `seeds/reading_action.csv`
marked slice 3 (`as_filed`, `to_usd`, `reported_in_usd`, `par_tagged_as_units`, `units_tagged_as_par`,
`bracketed_unsigned`, `cost_foreign_is_par`; `int_field_normalised`), and compared with production to
the dollar for fair value, cost and principal (D1), every difference listed with a cause. Corrections
are applied in slice 5, rates in slice 4.

A separate draft spec, `docs/text_fields_spec.md`, covers reading printed and label text into fields.
It is not part of this slice or of slice 3; it starts after the spine reproduces production. (The file
is untracked in this checkout.)

## State after slice 3 (amounts), 2026-11-22 (supersedes "Next: slice 3" above)

A passing build and agreement with production show the layer is consistent and agrees with the old
pipeline where stated. They do not show the data is correct: a value both pipelines read wrongly in
the same way counts as equal, and no test sees a field whose meaning changed.

### What is built

| Piece | What | Commits |
|---|---|---|
| Plan | `docs/2026-11-22-slice3-amounts-plan.md` | 81a17da6 |
| Task 1 | seed `concept_map` (every standard concept named once; no SQL names one), `cash_source`, row-store drift check, two slice 2 parked items | 43ab947e, fbb6cf65 |
| Task 2 | `int_field_read`: the five amount fields as filed, with unit, fact id and printed text | 8ba34a8b |
| Task 3 | `stg_fx_rate`, `int_field_rule` (which rule converts each field), `int_field_normalised` (the value after the rule); seeds `field_rule_default`, `action_field`; `reading_action` gained `built_early_for_field` | 12c5eb55, 7caf2b9b |
| Task 4 | `cmp_amount`: amounts against production, every difference with a cause; action `concept_is_cost`; split-bracket sign fix | 3c6e361c, 622833e3, 2e64f76e |
| Task 5 | CI fixture amounts and `tests/ci_fixture_expected_amounts.sql`; these records | a4189da1 |
| Final fix wave | F1 to F8 of the whole-branch review (below) | see "Final fix wave" |

Plain-language guide: `README.md`, "Amounts: reading and converting a field". Counts and causes:
`docs/baseline_amounts_2026-11-22.md`. Value-size rules for review:
`docs/owner_review_value_size_rules_2026-11-22.md`. Ledger and task reports:
`.superpowers/sdd/2026-11-22-slice3-amounts-plan/` (git-ignored).

Fund rules added to the wrapper copies in this slice (each with its evidence in the rule): Blue Owl
`reported_in_usd` for one cost (filing 0001812554-26-000047); Blue Owl `as_filed` share of net assets
for filing 0001812554-23-000022 (the filer tags the percent itself); Apollo two `concept_is_cost` rules
(its own cost concepts, 196 rows). Production's wrappers are unchanged.

### Not pushed

The slice 3 commits (81a17da6 to a4189da1, and the final fix wave after it) are local only. They have NOT run on GitHub. The
last push (ab299286, run 45015590307) ran slice 2: `warehouse` job passed; `frontend-build` and
`python-tests` failed for the reasons outside `warehouse/` given above (checked again 2026-11-22 with
`gh run view`, no change).

### How to run, and the last results

From the repository root, in PowerShell.

| Command | Last result |
|---|---|
| `.\warehouse\dbt.ps1 build` | `PASS=534 WARN=46 ERROR=0 TOTAL=580` after the final fix wave (Task 5: 503 / 43 / 546; slice 2 ended at 319 / 19 / 338) |
| `.\warehouse\.venv\Scripts\python.exe -m pytest -c warehouse\pytest.ini warehouse\pytests -q` | 144 passed |
| `.\warehouse\.venv\Scripts\python.exe warehouse\ci\run_fixture_build.py --work <empty folder>` | build `PASS=281 WARN=0 ERROR=0 TOTAL=281`; empty run of the two comparison models `PASS=2`; unit-test and drift step `PASS=24` |

The warnings are baseline tests above zero and within their ceilings. A changed seed column needs
`.\warehouse\dbt.ps1 seed --full-refresh --select <seed>` once in an existing database (a new database
needs nothing).

### Counts

Comparison with production, published basis, rows on both sides (60,675), compared quarters (the
three 2026-09-30 quarters are left out):

| Field | Equal | Differs | Empty here | Empty in production | Both empty | Not yet explained |
|---|---:|---:|---:|---:|---:|---:|
| fair_value | 60,673 | 2 | 0 | 0 | 0 | 0 |
| cost | 58,646 | 13 | 1 | 0 | 2,015 | 0 |
| principal_amount | 49,554 | 0 | 5 | 180 | 10,936 | 14 |
| principal_amount_currency | 48,803 | 201 | 81 | 730 | 10,860 | 0 |
| principal_amount_usd | 49,362 | 191 | 5 | 180 | 10,937 | 14 |
| shares | 7,496 | 157 | 91 | 19 | 52,912 | 0 |
| pct_of_net_assets | 20,112 | 0 | 0 | 0 | 40,563 | 0 |

JV schedules (10,740 rows): fair value and cost equal on every row with a value.

| Cause group | Rows | What it means |
|---|---:|---|
| needs_correction | 716 field rows (718 before the final fix wave) | a loaded correction sets the field and either production names the field or the correction carries production's value; corrections are applied in slice 5 |
| owner_review, unverified unit count read as principal | 107 principal, 107 dollar principal | production empties principal on equity and fund classes; this layer stores the tag, a unit count in the samples read, as a dollar principal (was "convention" until the final fix wave) |
| convention, count currency | 671 currency | principal taken from a share count: production leaves the currency blank, this layer writes USD. That the count is a dollar par is unverified |
| owner_review, "is a loan" stand-in | 59 per principal field, 34 shares (plus 15 JV each) | see open items |
| owner_review, "is equity" stand-in | 14 shares | same |
| old_wrong | 2 share of net assets, 2 principal, 2 dollar principal (all BCRED JV schedule) | production keeps 0.526 where 52.60 is printed; production empties a par a correction reclassed to loan |
| not_yet_explained | 14 principal, 16 dollar principal | 14 each: BCRED STRUCTURED_CREDIT units whose principal production empties, step not found. 2 dollar principal: an Apollo EUR / GBP principal correction production converted; this layer does not convert a correction, so the match is not shown |
| new_wrong | 0 | 85 sign and 196 cost rows found in Task 4, fixed, now equal |

Fields left empty in this layer, each with a ceiling: share of net assets none (was 30,759 before
`fraction_to_percent` was built early); principal `values_differ` 1 (Apollo, GBP and EUR); its dollar
principal 1; dollar principal `no_fx_rate` 130 (129 at 2026-09-30, the rate file ends 2026-09-11; 1
Apollo principal tagged KPW). `int_field_read` unresolved: cost 3, principal 1.

Sum check (positions against the filed total, step 1 basis): 25 fund-quarters do not tie, every one
explained by a named group within 6,000 dollars: BCRED 14 (cash rows, D13), Ares 3 and Apollo 5 (rows
production adds from corrections and stores), 3 with no filed total (2026-09-30). A tie of sums is a
proxy: it cannot see which row carries which value, or offsetting errors.

`int_source_row` (288,935 rows) and `cmp_row_set` (71,542) did not change in this slice (checked by
row snapshots in Tasks 1 and 4).

### Final fix wave (2026-11-22, after a4189da1)

The whole-branch review's findings F1 to F8, fixed in one dispatch. Report:
`.superpowers/sdd/2026-11-22-slice3-amounts-plan/final-fix-report.md` (git-ignored).

| Item | What changed |
|---|---|
| F1 | Every cause on shares and share of net assets has a ceiling, both bases (28 new baseline tests) |
| F2 | `needs_correction` only where production names the field or a covering correction carries production's value; 2 Apollo dollar principals moved to `not_yet_explained`, `correction_loaded_value_not_matched` (a EUR / GBP correction this layer does not convert); unit rows x22, x23 |
| F3 | `tie_break_same_effect` leaves out a loser that cannot be decided; new test fails on a tie-break between rules of different effect (ceiling 0; measured 0 of 462 per field; no value moved) |
| F4 | Cost read in two places pinned: equal on every position row except the 196 read under `concept_is_cost` (ceiling 196). Measured, not built: giving the subtotal rule the filer cost on those rows moves no subtotal decision |
| F5 | The 25 non-tying fund-quarters pinned by key (`sum_not_tied_pinned`); the sum check is now macro `sum_not_tied_rows` |
| F6 | `action_field` key test; every fund rule of a slice 3 amount action must reach an `action_field` row, with target `amount` or one of its fields (all pass; no wrapper changed) |
| F7 | The 107 equity-class principals are `owner_review`, `unverified_unit_count_read_as_principal`, not a convention; unverified items listed above |
| F8 | concept_map note; "normalised without a value" test; this file; CI README context counts |

Guard: `int_source_row`, `cmp_row_set`, `int_field_read`, `int_field_normalised` and `int_field_rule`
(all columns but `tie_break_same_effect`, which also did not move) are row-for-row unchanged;
`cmp_amount` changed only in cause and detail on 216 rows (107 + 107 + 2)
(`scripts/slice3/out/fw_guard_after.txt`). A passing build and agreement with production do not show
the data is correct.

### Owner decisions open

1. Unfunded-commitment and zero-value lines in the position set (D11, D15): still deferred until after
   reproduction.
2. HPS JV commitment lines: the fair value is that of the undrawn delayed-draw tranche, printed again
   in the JV schedule. Both pipelines carry it twice on 24 of 35 lines. Headline unaffected (JV rows
   are not published). Keep, drop or flag?
3. The two Apollo rollups (Chemicals Heubach, Media Material+): beneath each sits a position tagged
   except for a zero fair value printed as a dash; its cost equals the gap. This layer drops it,
   production publishes it at 0 from a correction. Which?
4. The 14 not_yet_explained principals (BCRED STRUCTURED_CREDIT units): trace production further, or
   accept as production's error?
5. The tie-break ruling (spec section 5 rule 1, amended): at equal priority a filing-named rule beats a
   feature-named one. Confirm, or make it a conflict (462 HPS rows per field would become unresolved).
6. The "is a loan" stand-in in the value-size rules (a debt term fact instead of production's text
   class), and keep / narrow / retire each `par_tagged_as_units` row mode
   (`docs/owner_review_value_size_rules_2026-11-22.md`).
7. Refreshing the currency rate file (ends 2026-09-11). Needs a download: owner's call.
8. Whether the findings ledger moves onto dbt (open since step 1).
9. Pushing the slice 3 commits.
10. The 107 equity-class principals (Blue Owl, Apollo, HPS; 3,615m fair value): this layer stores the
    principal tag as a dollar principal; in the samples read it holds a unit count. Now `owner_review`
    (final fix wave F7). Keep as principal, move to shares, or leave empty?

### Unverified (not errors found; values nobody has shown to be right)

| What | Rows | Why unverified |
|---|---:|---|
| Equity-class principals read from the principal tag | 107 principal, 107 dollar principal | a unit count in the samples read, stored as dollars (`owner_review`) |
| Principal currency USD on principals taken from a share count | 671 | production leaves it blank and converts as dollars; both agree on the amount; that the count is a dollar par is assumed, not checked |
| Published principals read as filed on rows with no debt term fact | 2,303: Ares 758, BCRED 43, Blue Owl 104, Apollo 20, HPS 1,378 | an upper bound on unit counts stored as principal, not a count of wrong rows; not measured (`scripts/slice3/q_final_checks.sql`) |

### Rulings made without the owner (slice 3), with the cost if wrong

| Ruling | Cost if wrong |
|---|---|
| Work in the main checkout, no worktree, as in slice 2 | A concurrent batch build would see `warehouse/` changes; it does not read them |
| Subagent commits carry "Co-Authored-By: Claude" rather than the session's model line | Trailer wording on a few commits |
| Task 1 (d) may move rows between causes if each is listed; counts by side must not move (0 moved) | A ceiling changes by a few rows |
| `cmp_row_set` rate check reads the seed's field `rate`, which now includes the cash-pay rate concept (0 rows moved) | A future rate-only row with only the cash-pay tag changes cause; visible in the cause ceilings |
| Fund rules for amounts tagged in a foreign unit only where the filing is the evidence or production's wrapper declares it; never from production's values | Some values stay empty until a cause is named |
| The sum check uses the step 1 basis only (fact_fund_period's A04 rule) | None: the stricter reading |
| At equal priority a filing-named rule outranks a feature-named rule; two still equal are a conflict | On the 462 HPS rows the other rule would be right (it gives the same value today) |
| `fraction_to_percent` built early for share of net assets only (production stores a percent: schema doc and code, not values) | A factor of 100 on one field |
| A missing row feature is an error (`feature_missing`, ceiling 0), not "no match" | One extra test |
| Blue Owl filing-scoped `as_filed` for share of net assets (filing prints 4.0 and tags 4.0) | 646 values off by 100 in one filing |
| Fix the split-bracket sign test now (85 rows, one filing) | A sign flipped on a row with an unrelated ")" cell; the unit case and the sum check guard it |
| Add `concept_is_cost` now for the filer that tags cost in its own namespace (196 rows) | 196 costs read from the wrong concept; today they equal production |
| Task 5 amends spec section 5 rule 1 and section 6.4 to match the build, and commits the slice 2 status edits | Owner reverts wording |

Implementer decisions with a cost, also not seen by the owner: production's `cost_reported` is the
compared cost column (identical to `cost` on all 71,477 rows; test ceiling 0); a principal taken from a
share count is given currency USD (671 rows differ from production's blank); the Port Arthur share of
net assets (printed 52.60) and the two BCRED JV principals are `old_wrong`; production's equity-class
list is copied into `cmp_amount`; Apollo's first cost concept rule is dated to 2023-03-31 only; the CI
fixture writes its share of net assets in the unit `pure`, as the five funds do (see Deferred).

### Deferred (minor, from the slice 3 ledger)

- Concept map: `test_no_concept_literals` asserts exactly 11 concepts; one FASB namespace literal stays
  in the `concept_rule_gaps` macro.
- `stg_row_store_drift` JSON path lookup breaks on keys with a quote or backslash (fails safe, unclear
  message); a missing store file is untested.
- `int_context_feature_fair_value_names_rule` uses NOT IN (null-unsafe).
- The `fv` CTE is repeated in five `baseline_filed_fair_value_*` tests; `cmp_row_set` derives the cash
  source itself instead of reading `int_source_row.cash_source`.
- `int_field_read`: one number in two units is unresolved while `int_context_feature` takes it (0 rows);
  `read_rule_id` is the min of two seed ids on a principal spanning two namespaces (0 rows); the
  status-columns test comment promises more than it checks; a diagnostic header mentions negatives it
  does not query.
- `int_field_rule`: the resolution block is duplicated (macro); `listed_rows_without_instrument` ignores
  the whole-filing rule's dates; `par_tagged_as_units` silently beats `cost_foreign_is_par` on one
  context. (`tie_break_same_effect` over-report: fixed in the final fix wave, F3.)
- Seeds: `column_types` config takes effect only on full refresh. (The `action_field` uniqueness test
  and the check that a fund rule's action and target reach a field: added in the final fix wave, F6.)
- `int_field_normalised`: `value_filed` on dollar-principal rows is the normalised principal, not a
  filed value; the 7-day rate boundary is not unit-tested; the model does not check the rate file's
  hash as production does; no test finds another filing that tags share of net assets as a percent.
- Unit units: unit tests and the CI fixture's older facts write `xbrli:pure` / `xbrli:shares`; real
  filings of the five funds write `pure` / `shares`. A filer writing the prefix gets no unit kind and
  no rule (unresolved, visible, counted).
- `cmp_amount`: `filer_concept_not_read` does not compare values; unit row x20 is refused by two
  conditions at once. (Indirect correction cover and the missing shares / share of net assets ceilings:
  fixed in the final fix wave, F2 and F1.)
- Copies of logic noted by the final review (final fix wave: deferred): the split-bracket test is
  written twice (`int_field_rule` `sign_placement` and `cmp_amount` `split_bracket`); "a principal
  taken from a share count is in USD" is written in SQL in two places (`int_field_rule`
  `principal_usd_row` and `int_field_normalised`); the step 1 basis rule (fact_fund_period's A04) is
  copied into the sum check (now macro `sum_not_tied_rows`).
- Process: one implementer sent inline Python once in Task 3 (stopped, no effect); commit 3c6e361c has
  the session attribution footer; two reviewer query files `scripts/slice3/q_review_t4_*.sql` are left
  uncommitted.

### Next: slice 4, rates

`int_field_read` and `int_field_normalised` extended to interest rate, PIK rate, spread and maturity.
Actions to build: `fraction_to_percent` (for rates), `rate_is_all_in`, `rate_is_cash_leg`,
`pik_only_is_coupon`, `pik_only_is_margin`, `printed_margin_cash_plus_pik`. The check "cash leg plus PIK
equals all-in" (spec section 7). Comparison with production as measured differences with causes (D1:
rates are "other fields", not to the dollar). Corrections are slice 5; `int_observation` and findings
are slice 6.

### After the final re-review (2026-11-22, slice 3 closed at aa6fcc48)

The final re-review (Opus) found every fix-wave item addressed and no new blocking issue. A passing
build and agreement with production do not show the data is correct.

Rulings made after the list above, each with its cost if wrong:

| Ruling | Cost if wrong |
|---|---|
| Cost defined in two models is held by a pinned equality test (ceiling 196), not by making the subtotal rule read the filer-concept cost. Measured: it would change 0 subtotal decisions | The subtotal check ignores cost on those rows until a later slice |
| The 107 equity-class principals are `owner_review` (a unit count read as principal, unverified), not `convention` | A label; the owner decides whether this layer should empty them as production does |
| Final-review findings triaged "later" or "drop" stay deferred; one fix wave only | Small defects carried into slice 4 |
| The four residual minors below are parked for the opening of slice 4 | A misleading comment; a test that could miss a null-reason row (0 today) |
| The slice 3 workspace (`.superpowers/sdd/2026-11-22-slice3-amounts-plan/`) is kept | Git-ignored clutter |

Parked for the opening of the slice 4 plan:

- `int_field_rule.sql:19` and `_intermediate.yml:326` name a test file that does not exist; the real
  one is `tests/baseline_int_field_rule_tie_break_different_effect.sql`.
- `scripts/slice3/q_fw_f4_subtotal_with_filer_cost.sql` has two fund names in SQL comments.
- `tests/int_field_normalised_names_rule.sql:22` is null-unsafe: a null value with a null reason passes.
- The 2 dollar principals moved by the correction check share the `not_yet_explained` ceiling (16)
  with the 14 others; they have no ceiling of their own.
- A tie-break whose only losing rule is undecidable is not checked (0 rows today).

## State after slice 4 (rates), 2026-11-23

A passing build and agreement with production show the layer is consistent and agrees with the old
pipeline where stated. They do not show the data is correct: a rate both pipelines read wrongly in the
same way counts as equal, a rate missing on both sides counts as "both empty", and no test sees a field
whose meaning changed.

### Where the work lives

Since 2026-11-23 (owner decision) the warehouse work is on branch `warehouse-dbt`, in the git worktree
`.claude/worktrees/warehouse-dbt`, cut at e44f990c from `ensemble-fp-experiment`. Four folders in the
worktree are junctions (links) to the main checkout: `warehouse\.venv`, `warehouse\data\filed`,
`data\output`, `.superpowers`. They are shared inputs. Remove them with `rmdir` before removing the
worktree, never with a recursive delete.

Operating notes:

1. A fresh Windows checkout writes some wrapper files with CRLF line endings. Until Task 5 the
   wrapper-drift check hashed raw bytes, so this raised a false "production wrapper changed". It now
   hashes the text with CRLF read as LF (`readings_loader` `store.text_sha256`, and the same expression
   in `stg_wrapper_drift`). In an existing checkout run `.\warehouse\load_readings.ps1` once after
   pulling this.
2. A seed that gains a column needs `.\warehouse\dbt.ps1 seed --full-refresh --select <seed>` once in an
   existing database (here: `action_field` gained `unread_input` in Task 3).

### What is built

| Piece | What | Commits |
|---|---|---|
| Plan | `docs/2026-11-23-slice4-rates-plan.md` | 4dcca972 |
| Task 1 | Flag on HPS JV commitment lines whose fair value is printed twice (`int_repeated_commitment_value`, 24 rows); per-detail ceiling for `cmp_amount`; slice 3 parked minors | 4dcca97..b8790dc |
| Task 2 | `int_field_read` reads the rate tag, the cash-pay tag, PIK rate, spread and maturity date (ten fields per position) | e44f990c |
| Task 3 | `int_field_rule` and `int_field_normalised` convert them: all-in rate, cash leg, PIK rate, spread, maturity date, `rate_kind`; legs check; `action_field.unread_input` | cc63ec05, 00b80611 |
| Task 4 | `cmp_rate`: rates against production, every difference with a cause; PIK-only readings switched off (ruling below) | 990713e6, dcf296e1 |
| Task 5 | CI fixture rates and `tests/ci_fixture_expected_rates.sql`; repairs (a) to (i) of the ledger; these records | 1f431224 and the records commit after it |

Plain-language guide: `README.md`, "Rates: reading and converting a rate". Counts and causes:
`docs/baseline_rates_2026-11-23.md`. Questions for the owner: `docs/owner_review_rate_readings_2026-11-23.md`.
Ledger and task reports: `.superpowers/sdd/2026-11-23-slice4-rates-plan/` (git-ignored).

### Not pushed

Nothing of slice 4 is pushed. The step "check the `warehouse` CI job with `gh run view` after the push"
is OPEN: it needs a push, and a push needs the owner's go. The other two CI jobs (`frontend-build`,
`python-tests`) failed on the last push for older reasons outside `warehouse/`.

### How to run, and the last results

From the repository root of the worktree, in PowerShell.

| Command | Last result |
|---|---|
| `.\warehouse\dbt.ps1 build` | `PASS=660 WARN=112 ERROR=0 TOTAL=772` (Task 4 ended at 648 / 91 / 0 / 739; slice 3 at 534 / 46 / 0 / 580) |
| `.\warehouse\.venv\Scripts\python.exe -m pytest -c warehouse\pytest.ini warehouse\pytests -q` | 146 passed (144 before Task 5) |
| `.\warehouse\.venv\Scripts\python.exe warehouse\ci\run_fixture_build.py --work <empty folder>` | step 4 `PASS=3`; build `PASS=313 WARN=5 ERROR=0 TOTAL=318`; empty run `PASS=2`; unit-test and drift step `PASS=33` |

The warnings are baseline tests above zero and within their ceilings.

### Counts (published basis, 60,675 rows on both sides, compared quarters)

| Field | Equal | Differs | Empty here | Empty in production | Both empty |
|---|---:|---:|---:|---:|---:|
| interest_rate (all-in) | 33,155 | 8 | 1,304 | 9 | 26,199 |
| interest_rate_cash | 2,450 | 72 | 234 | 6 | 57,913 |
| pik_rate | 5,215 | 90 | 126 | 13 | 55,231 |
| spread | 45,614 | 5 | 962 | 426 | 13,668 |
| maturity_date | 7,023 | 0 | 44,006 | 0 | 9,646 |
| rate_kind | 59,360 | 1,315 | 0 | 0 | 0 |

`not_yet_explained` 0 and `new_wrong` 0 on every field and both bases. Every open row has a cause:
`needs_correction` (corrections, slice 5), `needs_store_not_loaded` (an input not read yet: printed
text, identifier text, or one of two wrapper procedures), `owner_review` (production decides by the
size of the number). Maturity: only Apollo tags it; every other fund's maturity in production comes
from the printed row.

Left empty here by design, each under a ceiling (all rows, all quarters):

| What | Rows | Why |
|---|---:|---|
| Rows with only a PIK tag: all-in rate, cash leg and spread | 1,885 (Ares 1,195, Apollo 62, Blue Owl 460, HPS 168) | `text_not_read`: both PIK-only readings need the printed rate type and the loan class. The PIK rate itself is read |
| Spread on rows with a spread and a PIK rate (Blue Owl 321, Apollo 219) | 540 | `text_not_read`: needs the printed total margin |
| Values filed above 1 in a ratio unit | 767 (rate 679, PIK 20, spread 68) | `scale_not_decided`: not rescaled by size |
| Cash leg where no PIK rate is read | most rate rows | production leaves it empty too (ruling below) |

Two wrapper procedures are measured, not built: Ares `rate_only_contexts adopt_adjacent` (7 pairs),
HPS `pik_margin_reading whole_coupon` (about 171 candidate rows; production changed 49).

`int_source_row`, `cmp_row_set`, `cmp_amount` and every amount row did not change in this slice
(row snapshots in every task).

### Owner decisions open (slice 4)

From `docs/owner_review_rate_readings_2026-11-23.md` section 6 and the plan:

1. PIK-only rows carry no rate until printed text is read (1,885 rows). Wait for the text spec, or a
   dated filer-level rule with evidence.
2. Cash leg where no PIK rate is read: empty (as production's code) or equal to the all-in rate. 40,410 cash-leg rows of 74,495
   are empty for this reason (`no_pik_read`; 28,768 more have no fact). The PIK-only cash contract is carried by unmerged work:
   branches `asif-identity-20261113` and `codex-wip-20261114` on GitHub (the 2026-11-13 changelog line "cash = 0 for
   PIK-only coupons" refers to it).
3. PIK-only coupons: cash leg empty or 0 (moot while item 1 stands). Same unmerged branches as item 2.
4. Values filed above 1 in a ratio unit (767): production's size rule, a filer rule per filing, or
   leave unresolved.
5. The two wrapper procedures: build each as a general mechanism, or leave the rows as a named
   difference until slice 5.
6. The 540 spread-with-PIK rows: unresolved until the printed margin is read, or another reading.
7. `rate_is_cash_leg` with no PIK rate (0 rows today): unresolved here; production stores the tag as
   the all-in rate when the row text names no PIK.
8. Whether Blue Owl gets a rate reading at all (it tags no interest rate; spec section 10 is the later
   route).
9. Rows where the two rate tags and the PIK tag do not add up: 0 rows on the five funds today.
10. New in Task 5: unit kinds are read from the unit's text, so a filer writing `xbrli:pure` (the
    same unit as `pure`) gets no ratio kind and its rates are `unit_not_pure`. None of the five funds
    writes the prefix (0 rows); the CI fixture pins today's behaviour on one row. Read the unit by
    namespace instead (a model change), or leave it.
11. Pushing slice 4.

### Owner rulings on the list above (2026-11-23, in session)

Recorded, not yet built unless stated. Item numbers are those of the list above.

| Item | Owner ruling | Work it creates |
|---|---|---|
| 1 | Wait for printed text. No fund-level PIK-only rule now | None until the text spec |
| 2 | Cash leg = all-in rate where no PIK rate is read | BUILT 2026-11-23 (branch `warehouse-rate-rulings`): 40,410 cash legs set (reason `cash_equals_all_in`; Ares 11,775, BCRED 22,440, Apollo 305, HPS 5,890). `cmp_rate`: 30,573 published and 8,863 unpublished rows now `production_empty`, cause `convention` `cash_equals_all_in_owner_ruling` (own ceiling); 71 published rows moved from new_empty to differs under their old cause. Residual risk: where the rate cell prints the word PIK and no PIK rate is tagged, the cash leg is not stored (controller ruling R1, fix round 1): 69 rows unresolved `pik_printed_not_tagged` (67 published, 2 unpublished); 40,341 cash legs remain set to the all-in rate. Detail: addendum in `docs/baseline_rates_2026-11-23.md` |
| 3 | PIK-only coupon: cash leg 0 | None while item 1 stands |
| 4 | A rule per filer and filing, with evidence from the printed page. Not production's size rule | BUILT 2026-11-23 (branch `warehouse-rate-rulings`): 17 fund rules `ratio_value_is_percent` in the wrapper copies (Ares 6, BCRED 2, Blue Owl 3, Apollo 2, HPS 4), read by the new model `int_rate_scale`, applied per row only where the row's own print agrees. 759 numbers kept as a percent (rate tag 670, PIK 20, spread 69); every printed number agreed (0 missing, 0 disagree). `scale_not_decided` left: 6 rates and their 6 cash legs (was 679 / 679 / PIK 20 / spread 68). Every former `scale_decided_by_size_in_production` row now equals production. Newly scaled values that differ from production: 1 Ares cash leg (printed "6.00% PIK"; no longer stored since R1) and 3 HPS PIK rates and cash legs (whole-coupon class, existing cause; kept by R2, they contradict the printed coupon; the class holds 44 cash legs and 44 PIK rates). OPEN for the owner: the 6 left are Apollo 0000950170-24-094137 rate tags printed as margins ("S+610"): the tag holds a spread, not a rate, so no rule was written. Detail: second addendum in `docs/baseline_rates_2026-11-23.md` |
| 5 | Leave both procedures as named differences until slice 5 | None now |
| 6 | Wait for the printed margin | None until the text spec |
| 7 | Leave unresolved (0 rows) | None |
| 8 | Blue Owl keeps no rate until the later spec route; a computed rate is not a filed one | None |
| 9 | Leave (0 rows) | None |
| 10 | Read the unit properly in slice 5, with the unit mapping moved to data | Slice 5 |
| 11 | Push slice 4 | Done with this commit |

After items 2 and 4 were built (2026-11-23, branch `warehouse-rate-rulings`, two commits, not pushed):
build `PASS=684 WARN=104 ERROR=0 TOTAL=788`; `warehouse/pytests` 146 passed; CI fixture 3 / 332 / 2 / 34.
Rulings made by the implementer, not by the owner: the scale rule's author is written inside its
evidence text (a separate column would change every rule id); the printed reading (`percent` or
`basis_points`) is part of the rule's parameter; `basis_points` is allowed on a spread only; the
cause for ruling A is `convention` and is checked first in `cmp_rate`; the CI fixture has no scale
rule (the unit test `int_rate_scale_rules_and_print` covers the model).
Fix round 1 (controller rulings R1 to R3, table below): build `PASS=690 WARN=106 ERROR=0 TOTAL=796`; 146 Python
tests; CI fixture 3 / 339 / 2 / 35. Implementer choice in that round: `scale_rule_ids` is documented (it lists
every rate input read for the reading), not narrowed.

### Rulings made without the owner (slice 4), with the cost if wrong

From the ledger (`progress.md`). Each was made by the controller.

| Ruling | Cost if wrong |
|---|---|
| Task 1 (d) may change the cause or detail text of exactly the 2 correction-check principal rows of `cmp_amount` if a separate ceiling needs a separate label | 2 rows relabelled; visible in the snapshot diff; reversible |
| Task 2: the stop condition on the unit was read as covering the prefixed form `xbrli:pure` only (0 rows on the five funds). `utr:Rate` (28k Ares rate facts) was given the pure unit kind in Task 3 as one literal in the `unit_kind` macro (`macros/field_lists.sql`). The ruling asked for this as data; that was not done | Ares rates read on the wrong scale if the literal is wrong; a unit name sits in SQL |
| Task 5 (controller): the unit-kind mapping stays a literal in the `unit_kind` macro for this slice | A unit name sits in SQL until slice 5; no number at risk. Moving it to a seed is proposed for slice 5, where owner decision 10 settles its content |
| Task 3: a rate, PIK rate or spread filed above 1 in a ratio unit, with no filer rule for its scale, is unresolved `scale_not_decided`; never rescaled by size | A true rate above 100 pct is left empty (none expected); a percent tagged at or below 1 passes as a fraction, caught only outside 0 to 40 |
| Task 3: the 628 Blue Owl / HPS PIK-only rows with both readings stay `rule_conflict`, no reading picked (since Task 4 they are `text_not_read`, below) | 628 rows with no rate that production has |
| Task 3: a fund with one PIK-only rule gets it on every PIK-only row. REVERSED in Task 4 (next row) | was: 841 wrong rates; now none |
| Task 3: the cash leg follows production's code: empty where no PIK rate is read | Cash empty where it logically equals all-in; derivable later |
| Task 3: the 540 spread-with-PIK rows get their own reason `text_not_read` (ceiling 540); `feature_missing` stays an error at ceiling 0 | 540 spreads empty that production stores |
| Task 4: both PIK-only readings need printed inputs not read (`unread_input`); every row they would decide is `text_not_read` | 324 published rows (Ares 273, Apollo 51) where the old reading agreed with production now carry no rate; 90 more PIK-only rows in the excluded 2026-09-30 quarter were not compared; 841 wrong values were removed |
| Task 4: `production_corrected_no_loaded_store` stays under `needs_store_not_loaded` (2 published rows) | 2 rows under one cause instead of another |
| R1 (controller, fix round 1 of the rate rulings, 2026-11-23): under ruling A, where the rate tag's own printed cell contains the word PIK on its own (`int_rate_tag_cell`, regexp `(^|[^a-z])pik([^a-z]|$)` on the lowercased cell) and no PIK rate is read, the cash leg is unresolved, `pik_printed_not_tagged`, not set to the all-in rate. 69 rows (Ares 37, BCRED 7, Apollo 3, HPS 22; 67 published, 2 unpublished). `cmp_rate` cause `needs_store_not_loaded` `printed_pik_not_read` (67 published), checked before the correction rule | About 69 cash legs left empty that might equal the all-in rate |
| R2 (controller): the 3 HPS rows c-115 (0001838126-24-000061), c-376 (0001628280-26-020206), c-372 (0001628280-26-033248) keep their scale rules. The scale is right; their PIK tag holds the PIK margin where the page prints the whole coupon as PIK, the whole-coupon class the owner left until slice 5. Their stored PIK rate and cash leg contradict the printed coupon. The class: 44 published cash legs and 44 PIK rates differ from production (3 of them on scale-rule values) | 3 more rows in an already open class |
| R3 (controller): the 6 Apollo rate tags of 0000950170-24-094137 stay without a scale rule. Unlike R2, where the field is right (a PIK rate) and only its meaning within the coupon is open, these tags are in the wrong field: the page prints a margin ("S+610"), so storing them as the all-in rate would be wrong whatever the scale | 6 rates stay empty that production fills (with a margin) |

Implementer decisions in Task 5, also not seen by the owner: the rate expectations are a new test file
beside the amounts one (`tests/ci_fixture_expected_rates.sql`); the fixture keeps one rate in
`xbrli:pure` so the `unit_not_pure` behaviour is pinned; the `needs_store_not_loaded` cause ceilings
are now 0 (every detail has its own); the loader version is 5 (wrapper hashes changed format).

### Deferred (minor, from the slice 4 ledger; not done in Task 5)

- `int_field_normalised` makes two decisions and repeats a case block five times; split into a rate
  model (final review).
- `is_not_numeric` / `not_numeric_count` also mean "no ISO date": rename or comment (final review).
- Six near-identical `scripts/slice4/q_t1_snap_*.sql` files (final review).
- `is_commitment_line` is a heuristic (true on 2,271 Blue Owl rows); its description should say so.
- Field names listed in several places; no test that `read_field` = `field` on the amount rows of
  `concept_map`; no unit-test case for a nil maturity or white space round an ISO date.
- `pik_only_is_margin` unit test has no must-not-touch case; the legs check cannot fail on today's
  code (a regression guard only); `unit_not_pure` is assigned but not reported on spread and PIK rate;
  the `action_is_built` macro counts any slice 4 action as built for any rate field.
- A `cmp_amount_detail_max` / `cmp_rate_detail_max` key without a matching detail test leaves those
  rows uncounted (no guard).
- `cmp_rate_cause_rules` misses two paths; the owner-review file gives ranges, not per-quarter counts,
  for two items; fund names remain in comments of `dbt_project.yml`.

### Left for slice 5 (from the final review of slice 4)

- Split `int_field_normalised` into `int_amount_normalised` and `int_rate_normalised` with a union view, as the first task of slice 5, done only on a 0/0 snapshot diff.
- `int_field_rule` checks an unread input before a conflict at the same rank, so a tie between a text-needing rule and a decidable one would read `text_not_read`; return `rule_conflict` when the top rules are mixed.
- A guard test that every key of `cmp_amount_detail_max` / `cmp_rate_detail_max` has a matching detail test.
- `printed_margin_cash_plus_pik` is marked built in `seeds/reading_action.csv` while the spec says not built.
- No CI fixture row exercises a rate tag with no rate reading declared.
- Fund names remain in SQL comments of `int_filing_candidate.sql`, `int_role_structure.sql`, `marts/fact_fund_period.sql`, `tests/baseline_concept_rule_value_and_term.sql`.
- Move the unit-kind mapping (a literal in the `unit_kind` macro) to a seed.
### Next: slice 5, corrections

Slice 5 applies the loaded corrections (`stg_correction`: the two row stores and the wrapper
correction entries) to the converted values, and compares again. It opens with the owner decisions of
2026-11-23:

1. The list of correction stores that hold entries for the five funds (spec section 11, open point).
2. The two Apollo rollups with a zero-value position beneath: publish the position at 0, as
   production does (production does it by a correction).
3. A one-time trace, with a time limit, of the 14 BCRED structured-credit principals production
   empties; if the step is not found, record them as production's error.

Waiting on it: 716 amount field rows and 520 published rate field rows marked `needs_correction`.

### Plan after this slice (owner, 2026-11-23; a plan, not done)

One catch-up merge of the trunk into `main`, which needs the owner's explicit go. Then short branches
off `main`, one per slice; slice 5 would be the first. (Superseded 2026-11-24 by AGENTS.md: the trunk is
`dev`, `main` is the published site; slice branches come off `dev`. Slice 5 was cut from `dev`.)

## State after slice 5 (corrections), 2026-11-25

A passing build and agreement with production show the layer is consistent and agrees with the old
pipeline where stated. They do not show the data is correct. The corrections applied here are
production's own: applying them makes the two pipelines agree, and no check here compares a correction
with the filing. A value both pipelines hold wrongly in the same way counts as equal.

### Where the work lives

Branch `warehouse-slice5`, worktree `.claude/worktrees/warehouse-dbt`, cut from `dev` at 7eac03c0. Commits 5b200726
(plan) to the Task 6 commit, local, NOT pushed. The plan line "short branches off `main`" (Plan after this slice,
above) is superseded by AGENTS.md: the trunk is `dev`, `main` is the published site; slice branches come off `dev`
and are merged by pull request.

### What is built

| Task | What | Commits |
|---|---|---|
| Plan | `docs/2026-11-24-slice5-corrections-plan.md` (owner answers: all seven decisions as recommended, D20 to D26) | 5b200726, 744d28b8 |
| 1 | `int_field_normalised` split into `int_amount_normalised` and `int_rate_normalised` (a view unites them); macro `rate_reading`; seed `unit_kind`; slice 4 minors | 8dc29093 |
| 2 | Inventory of correction stores; the loader reads the two agent stores (loader version 6); seed `correction_field`; `stg_correction_rule` | df2de147, b8b052b4 |
| 3 | Corrections applied to amounts and to the row set: `int_correction_target`, `int_correction_screen`, `int_correction_fair_value_cell`, `int_row_corrected`, `int_field_reread`, `int_correction_application`, `int_field_corrected` | 253ff75d, d2378a8f, 2b476c24 |
| 4 | Corrections on rates (the rate reading runs again on corrected inputs); `int_rate_adjacent` (Ares rule, D24); `int_rate_corrected_input`, `int_rate_corrected` | 33ae2adb, da17b7e9 |
| 5 | `cmp_row_set`, `cmp_amount`, `cmp_rate` read the corrected values; BCRED trace | 615f863e, 282283ad (review fixes) |
| 6 | Consolidation measurements (baseline section 5), CI fixture corrections, these records | the Task 6 commit |

Plain-language guide: `README.md`, "Corrections: what is applied and what is recorded". Counts and causes:
`docs/baseline_corrections_2026-11-24.md`. Ledger and task reports: `.superpowers/sdd/2026-11-24-slice5-corrections-plan/`
(git-ignored).

### How to run, and the last results

| Command | Last result (2026-11-25) |
|---|---|
| `.\warehouse\dbt.ps1 build` | `PASS=830 WARN=115 ERROR=0 TOTAL=945` (slice 4 ended at 690 / 106 / 0 / 796) |
| `.\warehouse\.venv\Scripts\python.exe -m pytest -c warehouse\pytest.ini warehouse\pytests -q` | 175 passed (146 before the slice) |
| `.\warehouse\.venv\Scripts\python.exe warehouse\ci\run_fixture_build.py --work <empty folder>` | step 4 `PASS=3`; build `PASS=428 WARN=5 ERROR=0 TOTAL=433`; empty run `PASS=2`; unit-test and drift step `PASS=45` |

### Counts

Outcomes of the 4,411 loaded corrections (4,414 targets: one identifier text can name several rows):

| Outcome | Targets | Main reasons |
|---|---:|---|
| applied | 1,508 | (amounts, rates, companions; 60 contexts become positions) |
| no_op | 154 | `equal_to_normalised` 126, `evidence_only` 16, `already_absent` 9, `procedure_not_built` 3 |
| rejected | 1 | `bridge_ambiguous` (one Blue Owl identifier names two contexts in production) |
| failed | 8 | `rate_reading_unresolved` 7 (Blue Owl), `conversion_unresolved` 1 (the Apollo cost, owner item c) |
| deferred | 2,743 | `field_not_held` 2,541 (names, classes, industry, reference-rate text, relabels), `no_companion_column` 202 |

Rows corrections make positions: 60 (`correction_supplies_fair_value` 44 Apollo zero lines, `correction_supplies_term`
8, `correction_adds_row` 8 Ares). The production bridge: 67 corrections (D21, a debt).

Comparison with production on the corrected values (Task 5, with the Part A labels of Task 6):

- `needs_correction` was 716 amount rows, 598 rate rows (454 published) and 52 position rows; now 0 everywhere except
  the one Apollo cost (own ceiling 1).
- `not_yet_explained` and `new_wrong`: 0 on every field and basis, except the 2 `cmp_row_set` rows unchanged since
  slice 2.
- No published fair value, cost or principal that was equal before the slice differs now.

Consolidation measures (baseline section 5): all 4,411 corrections are pinned to one row; 8 agent rules are
reusable (all row removals, not applied here). 1,732 of 3,978 value corrections make the same fix to the same
position (production's position id) in two or more quarters; 1,122 of them are on fields this layer does not hold
yet.

### Owner decisions open (slice 5)

| # | Question | State now |
|---|---|---|
| a | Two Apollo spreads (0000950170-24-031479 C_1de7bac0, 0000950170-24-058684 C_a98dfaae): a PIK correction makes the row's spread rule need the printed total margin. Keep the spread as before (4.5, production's value), or leave it unread like its filed peers? | Left unread. `cmp_rate` `owner_review` `pik_correction_leaves_spread_unread`, own ceiling 2 |
| b | The 14 BCRED structured-credit "Units" lines: is the amount a par or a unit count? (next to D17) | Production empties the principal (traced, baseline 4.4); here `owner_review` `principal_emptied_before_section_reclass`, 14 + 14 |
| c | One Apollo cost differs from production (0000950170-24-094137 C_f9b16d68; production 41,554,000). This layer cannot sign the untagged value without its print, so the correction fails (`conversion_unresolved`). An exception to D1 "cost to the dollar": acknowledge it, or fix it (read the print) | Recorded exception, own ceiling 1 |
| d | The production bridge (D21): 67 corrections find their row through production's holdings file. A named debt: they must be re-keyed by context before this layer can replace production | Built, ceiling 67 |
| e | 7 Blue Owl rate corrections no rule can read (`failed`): the rows keep their rate fields as before. Production has no rate on them either | Left failed, both sides empty |
| f | Push branch `warehouse-slice5` and open the pull request into `dev` | Not pushed |

### Owner answers on items a to f (2026-11-25, after the slice)

Detail and evidence: `docs/baseline_corrections_2026-11-24.md` section 6. Branch `warehouse-slice5-owner-items`,
cut from `warehouse-slice5`. This block supersedes the "State now" column of the table above.

| # | Owner answer | State now |
|---|---|---|
| a | Asked how production got 4.5: it is the filed spread tag times 100 (the PIK rate 4.5 is a correction). No change asked | Left unread, ceiling 2, until the printed text is read |
| b | "check" | Checked on all 14: principal equals cost to the dollar, USD, a maturity date. A dollar amount. Now `old_wrong` `principal_emptied_before_section_reclass`, 14 + 14. The header reads "Par Amount/Units" and does not settle it; footnote (1) not read |
| c | Asked why this value and not the others; fix agreed | Fixed: a value a correction supplies is not put to the printed-sign test. The cost applies and equals production. Ceilings now 0. applied 1,509, failed 7 |
| d | "understood" | Unchanged: 67 corrections, a named debt |
| e | Asked for an example (Aptive Environmental, Blue Owl, 12.00% (6.00% PIK)) | Left failed. Candidate for the consolidation exercise: a Blue Owl reading for a fixed coupon tagged as a spread |
| f | "yes" | Pushed; pull request 22 into `dev`. CI: `warehouse`, `python-tests`, `frontend-build` passed; the Vercel preview deployment failed (not examined) |

Results on that branch (2026-11-25): `.warehousedbt.ps1 build` `PASS=833 WARN=113 ERROR=0 TOTAL=946`; `warehouse/pytests` 175 passed. The CI fixture was not run locally (it names nothing changed here); the pull request run covers it. Ceiling raised: published costs changed by a correction 21 to 22 (the Apollo cost, named in `dbt_project.yml`).

Also open, not owner questions yet:

- HPS whole-coupon PIK is not built (D24): a named difference, 44 cash legs and 44 PIK rates.
- The printed rows of the 7 Ares adjacent pairs were not opened (values equal production's on every tagged field).
- The review minors parked in the ledger (Deferred, below).

### Rulings made without the owner (slice 5), with the cost if wrong

From the ledger (`progress.md`, every `Ruling:` line). Each was made by the controller.

| Task | Ruling | Cost if wrong |
|---|---|---|
| Plan | The root `.gitattributes` may be edited only to add a `-text` line for a new hash-bound file; nothing else outside `warehouse/` except the Task 6 changelog entry | One extra line in a root file |
| Plan | Owner answer (b) (apply a zero fair value only where the print shows a dash or zero) binds Task 3 over its "all 44" text | None |
| 1 | `seeds/manager_brand.csv` stays exempt from "no fund name in a seed": it is a generated reference list of all funds, not a rule | One seed carries fund names until it moves to a source |
| 1 | The implementer's foreign-currency pattern (any three capitals except USD) replaces the brief's faulty one | None measured |
| 1 | Seed rows `iso4217:USD/shares` and `utr:Q` (kind other) accepted | None: no value reads them |
| 2 | Four stores outside the plan's table (`agent_anchor`, a `.proposed` section bridge, `fund_highlights_wrappers`, `position_id_registry/retirements.csv`) are not holdings corrections | A value-changing store not applied; Task 5's comparison would show it |
| 2 | Production's B2 "interest_rate 0.0 kind cash" was loaded as `interest_rate_cash`, never as the all-in rate; superseded by the 2026-12-01 review fix below | One Ares row's rate legs |
| 2 | The loader's silent skip of `.review.` files becomes a load error (done in Task 3) | A build stops on a file production would load |
| 3 | The 8 Ares `add_row` contexts may be promoted although their role rule is 1 (owner decision 1 approved loading them; all 8 match production to the dollar) | 8 rows and their ceiling come out |
| 3 | The move of six model bodies into macros stands (tables identical row for row) | A future macro edit affects both runs |
| 3 | Extra models `int_correction_screen`, `int_correction_fair_value_cell`, `int_field_reread`, the FX-rate columns and four new outcome reasons accepted, each under a ceiling | Surface area only |
| 4 | Three `text_not_read` ceilings +1 (Ares c-1268, a taker that takes only a PIK rate) and `cash_equals_all_in` +3 (c-1446, c-1475, c-165), each row named | 4 rows hidden under a ceiling |
| 4 | The printed rows of the 7 adjacent pairs were not opened (the brief asked for 3); values equal production's on every tagged field | A pair both pipelines take wrongly |
| 4 | Review minor 3 (two Apollo spreads lose a value production keeps) is a named difference and owner item (a); reading not changed | 2 spreads empty that production holds |
| 5 | The 14 BCRED principals become `owner_review`, `principal_emptied_before_section_reclass` (done in Task 6 Part A) | A label |
| 5 | Currency detail `filled_principal_currency_blank_in_production` (2) becomes `old_wrong`; `untagged_principal_currency_blank_in_production` (3) stays `convention`, listed as unverified | A label |
| 5 | The Apollo cost that differs from production is a recorded exception to D1, owner item (c) | One cost differs |
| 6 | The wider repeat definitions (the quarter taken from the production row; every repeating fix counted) are the main measure, 1,732; the plan appendix's narrower ones, 1,707, are stated beside them and reconcile exactly | The owner reads 1,732 where 1,707 was meant |

### Deferred (minor, from the slice 5 ledger)

- Task 1: the fund-name guard does not scan `dbt_project.yml` or `pytests/`; 12 copies of the unit_kind input in
  unit tests; a hard-coded target list in `reading_rule_amount_action_has_field.sql`; `rate_rule_wide` takes cik and
  report date from the interest_rate row only; one line over 120 columns.
- Task 2: no automated test that a drift failure fails; floats stored with `repr` in `agent_stores._text`.
- Task 4 review: no unit test of `int_rate_corrected_input`; the branches `pik_above_rate`, `kind_not_decidable`,
  `rate_reading_unresolved` are untested; no unit test of a taker reading its giver's facts;
  `int_field_corrected_rate_legs` cannot fail today; a kind correction equal to the kind before is not an override
  (0 rows); context ids that are UUIDs have no number for the adjacent rule (check before funds 0001766037 and
  0001859919 come into scope); the brief's "6 published rows" was 5.
- Task 5 review: `correction_applied_value_differs` is checked after the mechanism rules and tests only the field's
  own correction id (0 rows affected today); the reviewer's snapshot comparison used the implementer's files.
- Final review: `owner_review|principal_emptied_before_section_reclass` keeps the old signature as its condition
  (nothing checks the section re-class happened; ceiling 14 stops growth, not a swap); `needs_store_not_loaded` is
  also used for production steps not built here (for example the dedupe fill), a pattern older than this slice; the
  README Corrections section says "removing it from the store and reloading" of stores that are production's and
  read-only; the Blue Owl exclusion that selects one identifier is classed reusable by hand; the CI fixture has no
  failed correction; the over- and under-counts of the repeat measure (baseline 5.4).

### Left for slice 6

Owner clarification of D5 (2026-11-25, spec D28): every unresolved row or field is either corrected (it leaves the
list) or deliberately marked as ignored with a reason. The review list is a work queue that goes to zero, not a
report. Slice 6 needs a place to record the "ignored" decision.

- `int_observation`: one row per position, date and field, the published value with its rule and correction
  (spec section 6, the model after the corrections).
- Findings: a correction that did not apply (rejected, failed), an unresolved field and an unresolved row become
  findings (spec section 7, D5).
- The first-run review list for the owner (D5): every unresolved row and field listed once; later runs list only
  new ones.

## RESUME HERE (updated 2026-11-25, after slice 5)

Slice 5 (corrections) is built and committed on branch `warehouse-slice5` (worktree
`.claude/worktrees/warehouse-dbt`), pushed, pull request 22 into `dev`. The owner answered items a to f on 2026-11-25
("Owner answers on items a to f" above; the changes are on branch `warehouse-slice5-owner-items`). Earlier text: next were the owner's answers on
the six open items there (a to f; f is the push and the pull request into `dev`), then slice 6
(`int_observation`, findings, the first-run review list). Branches come off `dev`, not `main` (AGENTS.md).

The text below is the earlier RESUME HERE (after slice 4), kept for its history.

Slice 4 (rates) is built and committed on branch `warehouse-dbt` (worktree
`.claude/worktrees/warehouse-dbt`), NOT pushed. Read "State after slice 4" above. Next: the owner's
answers on the slice 4 decisions, the push and the CI check, then the merge into `main` and slice 5.

The text below is the earlier RESUME HERE (after slice 3), kept for its owner answers.

Slice 3 is closed and pushed (branch `ensemble-fp-experiment`). Nothing is running. Build 2026-11-23:
PASS=534 WARN=46 ERROR=0; 144 Python tests; CI fixture passes locally.

Owner answers, 2026-11-23:

1. Push: done, with `docs/agent_changelog.md` committed whole.
2. The 18 slice 3 rulings: the owner CONFIRMED all 18 (2026-11-23), the tie-break included (a
   filing-named rule beats a feature-named one at equal priority; example shown: HPS 2026-03-31,
   Radwell Parent, LLC 1).
3. The 166 unit-count principals: empty them, as production does (D17 in `intermediate_spine.md`).
   NOT built. No label or term-fact feature separates them (measured); production separates them by
   its text class. They stay `owner_review` in `cmp_amount` until the text spec supplies the class.
4. Currency rate file refreshed from FRED: now ends 2026-11-13 (was 2026-09-11). Additive: no
   earlier rate changed (compared row by row). Principals with no rate fell from 130 to 1 (an Apollo
   principal tagged KPW). This is production's reference package too: its hash changed, so the next
   production build converts the 2026-09-30 principals and its release fingerprint moves.
5. BCRED cash basis (D16): fund rule `filed_total_excludes_cash` in `warehouse/wrappers/0001803498.json`,
   read by macro `filed_total_excludes_cash_declared` (sum check and `fact_fund_period`). Non-tying
   fund-quarters fell from 25 to 11 (Ares 4, Blue Owl 1, Apollo 6; three of them are 2026-09-30 with
   no filed total). The BCRED quarters left the pinned list, so a BCRED quarter that stops tying
   without cash fails the build. Basis: numbers only; the printed schedules were not read, and why
   the filed cash-equivalents figure is empty for BCRED was not examined. A declaration cannot see a
   non-cash row wrongly tagged cash that offsets a missing row.

Owner decisions of 2026-11-23 on the items under "Owner decisions open" above (the owner took the
recommended option on each; none is built yet):

- HPS JV commitment lines carried twice (item 2): flag them, decide keep or drop after reproduction.
  The flag is not built; it joins the parked items that open the slice 4 plan.
- The two Apollo rollups with a zero-value position beneath (item 3): publish the position at 0, as
  production does. Production does it by a correction, so it is built in slice 5.
- The 14 BCRED structured-credit principals production empties (item 4): trace once in slice 5, with
  a time limit; if the step is not found, record them as production's error.
- The value-size rules, `par_tagged_as_units` row modes and the "is a loan" stand-in (item 6): keep
  all as they are until the text spec, then review.
- Items 1 and 8 stay deferred, as below.

Still deferred by the owner until after reproduction: commitment and zero-value lines in the
position set; the findings ledger on dbt.

Next work, once the owner says go: write the slice 4 (rates) plan. It opens with the five parked
minors in the section above. Then slice 5 (corrections; 716 rows wait on it), then slice 6.

Agreement with production is not correctness. Unverified: 671 principal currencies taken as USD;
2,303 published principals on rows with no debt term fact.

## State after text slices A and P (2026-11-26) - READ THIS FOR THE TEXT WORK

Branch `warehouse-text-spec`, pull request 23 into `dev`. Slice 5 (pull request 22) is merged into `dev`.

- Specs: `text_fields_spec_2026-11-19.md` governs the method (owner decisions 19-T1 to 19-T13); `text_fields.md` holds
  measurements and section 0 reconciles the two. Plan: `2026-11-26-text-plan.md`. Order decided by the owner: A, P, R,
  then L beside them, C, I, F.
- Slice A done (`baseline_text_agent_a_2026-11-26.md`): Agent A's Apollo label grammar agrees with the tags on 98.5%;
  the differences are stale labels. Owner's view: good enough to keep. Recorded: the tag first, then the printed cell,
  the label grammar as second source and check.
- Slice P done (`baseline_page_structure_2026-11-26.md`): nine models `int_page_*` and `int_position_heading`; two fix
  rounds, three reviews. Full build `PASS=904 WARN=119 ERROR=0 TOTAL=1023` plus one test added after (run alone, passes).
  Columns are settled. Heading LEVELS are a default only: owner agreed 2026-11-26 that what a heading means, and which
  heading is the parent, is decided by a per-fund heading rule in slices C and I, not by more general code.
- The full build needs `--threads 2` on this machine: with 4 threads `int_page_cell` ran out of memory at about 8 GB
  free. Not yet made cheaper.
- Not built in P: the check that printed subtotals equal the rows beneath (plan P4), and applying the wrappers' existing
  rules through the page models (plan P5). Both move to slice R.
- Owner questions waiting: 2,271 Blue Owl published positions (from 2024-12-31) have their fair value printed only in
  the unfunded-commitment table, with no cost (a slice 2 scope question); the three questions in the plan.
- Next: slice R (column headers and rate cells), the first slice with agent runs. Starts on the owner's go.

### Owner answers, 2026-11-26 (after slice P)

- The 2,271 Blue Owl published positions printed only in the unfunded-commitment table: keep them published.
- Agent stability experiment run (`baseline_text_agent_stability_2026-11-26.md`): Sonnet and Haiku equally accurate
  (138 to 140 of 144); Haiku used twice the tokens; "all four runs agree" still accepted one wrong header. So
  agreement is a filter and the check is the acceptor. Recommendation waiting for the owner: one model, run twice
  with options reversed, Sonnet by default.
- Base rates: only a SOFR table exists; it covers about 85 to 90% of floating-rate rows. Other tables need a download
  and the owner's go.
- Owner, 2026-11-26: the model for slice R is Sonnet, run twice with the options reversed, plus the check. The
  base-rate check uses the SOFR table only for now. Evidence: `baseline_text_agent_stability_2026-11-26.md`.

## State after text slice R (rate columns), 2026-11-26 - READ THIS FOR THE TEXT WORK

Branch `warehouse-text-spec`, pull request 23 into `dev`. Last commit of the slice: `3a9d0a9d` (fix round 2).
Last results: full build (`--threads 2`) `PASS=1154 WARN=130 ERROR=0 TOTAL=1284`; 185 Python tests; CI fixture
`PASS=747 WARN=5 ERROR=0 TOTAL=752`. Fix round 2 was not independently reviewed (phase 3 and fix round 1 were).

Agreement with the filer's tags, its legend, public rate series or production is consistency, not correctness. No
page was read by a person.

### What is built

| Phase | What | Account |
|---|---|---|
| 1 | Rate columns, text shapes, worklist, bundles (`int_text_cell`, `int_text_column_unit`, `int_text_shape_unit`, `int_text_worklist`, `int_text_bundle`) | `baseline_text_rates_phase1_2026-11-26.md` |
| Agent run | Sonnet, one API request per column, twice with options reversed; run 3 is the run of record (`text_runs/2026-11-26_rates_run3/`) | `baseline_text_rates_agent_run_2026-11-26.md` |
| 2 | Proposals as seeds and the checks: printed number against tag, leg arithmetic, base level against FRED series, legend per filing; verdict per column, shape, role, code | `baseline_text_rates_phase2_2026-11-26.md` |
| 3 | Accepted rules written into the five wrapper copies by `scripts/text/accepted_rules_to_wrappers.py` (loader version 8); read model `int_text_rate_read` (reference rate, spread, floor, all-in, cash, PIK rate, PIK spread, rate type, each with rule id and grade); constraints `int_text_rate_constraint`; held values `int_text_rate_held`; findings `int_text_rate_finding`; seeds `reference_rate`, `reference_rate_name` | `baseline_text_rates_phase3_2026-11-26.md` (sections 14 and 15 are the fix rounds) |

Grades on every value: `checked` (a check accepted the rule), `matches_few_rows`, `untested`, `owner`.

### Owner decisions (2026-11-26)

The 13 decisions and the owner's answers are in `owner_review_text_rates_2026-11-26.md` ("Owner's answers"). Short:
all accepted; floors read as their own field, grade untested; an untested reading is preferred to a missing one; a
number with no rate code that equals the all-in rate is a fixed rate; "Base Rate" is stored as printed.

Design agreed the same day (plan section "Shared-model constraints and findings", K1 to K11): a field's meaning is
fixed by constraints in one shared model, the same for every fund; dbt tests detect, a decisions store remembers;
one finding per fund, constraint and rule with a stable id; the decisions table belongs to slice 6.

### Counts (after fix round 2)

- Rates production leaves unread (`cmp_rate`): 1,552 (1,407 positions). Now read: 613; 461 equal production, 152
  differ. The earlier figure 1,772 cannot be traced; do not use it.
- Readings blocked by constraints 1 to 3: 5, kept as held values. Reference rates `code_undecided`: 64 (the spread
  is read).
- Constraint 5 (all-in near reference level plus spread) fails 306 rows: 168 in 2022; 64 SOFR failures in 2024 to
  2026 are not explained.
- Findings: 58 (BCRED 41, Ares 8, HPS 7, Apollo 2).
- Production errors found: Apollo K and T held as SOFR (15), HPS BS and BB (10), a fixed rate held as a spread on
  17 positions (BCRED 11, HPS 6), BCRED 2022-09-30 rate tags one row off (9 positions).

### Rulings made without the owner, with the cost if wrong

- Ares "#% PIK" Coupon cells are read as the all-in rate and the PIK rate (under owner item 9). 1,130 all-in rates
  production does not hold: preferred 711, common equity 173, fund 9, loans 237. If a PIK dividend is not an
  all-in rate, the 893 equity and fund values are wrong in meaning; decide in slice C.
- Blue Owl numbers in the "Cash" column on rows whose "Ref. Rate" prints "N/A" are fixed rates, grade untested
  (21 positions, under owner item 11).
- A legend entry is not carried across a filing that gives the code two names: 25 positions stay unread.
- A printed value that differs from the filer's tag is left unread and listed (31 positions), except the BCRED
  2022-09-30 rows.

### Open for the owner

1. Does "spread" include the PIK margin (production does; here it is the cash margin only: the cause of all 152
   differences)? Is a PIK margin beside a reference rate a PIK spread or a PIK rate (stored as PIK rate today)?
   Recommendation: cash margin only; PIK spread for a margin over a reference rate.
2. Is a PIK dividend on preferred stock an all-in rate (893 Ares rows)? Recommendation: decide in slice C.
3. Push of the commits after aa94b332.

Owner's answers, 2026-11-27: item 1, three fields as for rates: `spread` (total margin), `spread_cash`,
`pik_spread`; a PIK margin over a reference rate is `pik_spread`. Not built: it is task L0 of
`2026-11-26-text-slice-l-plan.md`. Item 2: decide in slice C. Item 3: the slice L plan commit `e7b48323` and this
record are committed, not pushed.

Slice L, owner's answers 2026-11-27 (plan questions 1, 2, 8): the page leads for issuer and instrument; the issuer
is held as printed (unique identities later); BCRED and HPS `instrument_text` only from the " - " text in the cell.
Questions 3 to 7 and 9: recommendations accepted. Go to build given 2026-11-27 (L0 first). Production's matcher was read the same day (not measured): the
label is an exact key within a filing and, through `position_key`, in one cross-quarter tier with no maturity veto;
the other tiers use the issuer name cut from the label. Raw-label stability across quarters has never been measured.

### Measured, not built

- Row roles against the printed row label (`scripts/text/q_k_role_page.sql`): no position sits on a row labelled
  Total or Subtotal (about 72,800 judged); 111 unresolved rows do (Apollo 72, Blue Owl 39) and are probably
  aggregates; 1,681 positions whose facts span several rows were not judged. The row role is built by slice 2's
  rules from labels and amounts; the filing does not provide it, and no check used the page before this.
- Reference-rate currency against principal currency (`scripts/text/q_k5_currency.sql`): 853 positions differ.
  593 are Ares, whose principals are all held as USD while the page prints foreign benchmarks. The other four
  funds: 260, mostly SOFR on a euro or sterling principal, causes not separated. BCRED "S" as SONIA is supported
  (4 SONIA rows with a non-sterling principal). A flag, not a hard constraint.

### Not done

- The note printed under Ares' schedule (the "alternate base rate" sentence) is not captured: it needs a new
  filed table, parser version 4 and a re-parse of the 86 cached filings. Design in the phase 3 account, section 10.
- K8 (map constraints to production's ledger rule ids), K6 and K7 (decisions table, agent routing: slice 6).
- Finding-id stability across two real builds is untested (the CI fixture has no rate rules).
- From slice P: the subtotal sum check, a cheaper `int_page_cell`, the "changed" worklist state.

### Next

Slice L (the label), then C (class and lien), I (industry; open it with the subtotal check and the 111 unresolved
rows), F (footnotes; the Ares note belongs here). Plan: `2026-11-26-text-plan.md`.

## State after text slice L (issuer and instrument), 2026-11-27 - READ THIS FOR THE TEXT WORK

Branch `warehouse-text-spec`, pull request 23 into `dev`. The slice ran from `125a8615` (plan `2026-11-26-text-slice-l-plan.md`) to the
task L10 commit; task L9's last commit is `d3c5c98c`. Nothing is pushed: the branch is local past `origin` at `a06df921`.
Results at L10 (2026-11-28): full build (`--threads 2`) `PASS=1407 WARN=138 ERROR=0 TOTAL=1545`; 378 Python tests; CI fixture build
`PASS=972 WARN=5 ERROR=0 TOTAL=977`, unit step `PASS=105`, second build `PASS=66`. WARN was 130 before the slice. The final fix wave changed
these: its lines are under "After the final review" at the end of this section, which also says what the wave changed in the counts below.

**What this slice does not show.** Agreement of page and label is consistency between two readings of text the same filer typed. Agreement
with production, and with a correction, is consistency too. No person read a page. The residue run accepted no rule, so the agent method is
unproven for names. A passing fixture shows the rules run as stated on invented rows. None of this says a name is right.

### What is built

Account of each task: `baseline_text_label_2026-11-27.md`, one section per task (section 10: the final counts and this task). Fund-specific
facts are rule rows in the wrapper copies (`reading_rules`), loaded by `readings_loader/` (loader versions 9 to 13); no model holds a CIK.

| Task | What | Models (grain) |
|---|---|---|
| L0 | The spread is three fields: `spread` (total), `spread_cash`, `pik_spread`, each with rule and grade | `int_text_rate_read` (one row per position; gained columns), `int_text_rate_constraint` (check c6) |
| L1 | The label row; relabels applied | `int_label` (one row per labelled context) |
| L2 | The label split patterns as rules (`label_split`), each with cases | wrapper rules, seed `label_split_default`, `label_part_pattern` |
| L3 | The label cut into parts, one reading per label | `int_label_read` (per labelled context), `int_label_part` (per context, part, level), `int_label_outcome` (per labelled context: split, issuer_only, unparsed) |
| L4 | The printed page read for issuer and instrument (`label_source` rules) | `int_page_name_rule` (per rule), `int_page_name_cell` (per published position) |
| L5 | The read: the page leads, the label checks | `int_text_name_read` (per context, part, level), `int_text_name_held` (per context and constraint), `int_text_name_withheld` (per context), `int_text_name_finding` (per finding id), `int_text_name_agreement` (per fund, quarter, part) |
| L6 | The residue: labels no rule reads, units, bundles, proposals and the checks on them | `int_text_name_unit_member`, `_unit_label`, `_worklist` (per unit), `_bundle` (per proposable unit), `int_text_name_proposal_rule`, `_case`, `_fit`, `_page`, `_break`, `_ladder`, `_verdict` (per run and unit); seeds `text_name_proposed_rule`, `_case` |
| L7 | Constraints N1 to N10 and word flags | `int_text_name_constraint` (per context and constraint), `int_text_name_word` (per published text); seed `name_word` |
| L8 | Name corrections as a test set, then applied | `int_correction_name` (per correction target), `int_name_corrected` (per position and field) |
| L9 | This layer against production, one cause per difference | `cmp_name` (per context and field; not built in CI) |
| L10 | The CI fixture, the sweep of the tests, the records | `warehouse/ci/`, `tests/ci_fixture_expected_names.sql`, `warehouse/README.md` section "Names" |
| Final fix wave | One published basis for names (after corrections); the checks a correction-made position needs | `int_name_corrected` (gains `has_page_row`, status `no_page_row`), `int_name_corrected_constraint` (per published position and check), `int_name_corrected_finding` (per finding id), `int_name_corrected_listing` (per unit, worklist form) |

Rule kinds: `label_split` (a pattern with named parts, or a `cut` at a separator, or a `head_cut` at the printed headings), `label_marker`,
`label_source` (a column, a carry from the row above, or a cut of the issuer cell at " - "). A published value carries `rule_id` and a grade
(`checked`, `matches_few_rows`, `untested`, `owner`). Every page rule in the data is `untested`, so `checked` means only that the label's part
equals the printed text.

### Owner decisions of 2026-11-27 and how each was built

| Decision | How it is built |
|---|---|
| The printed page leads for issuer and instrument; the label is the check | `int_text_name_read` takes the page value where the page has one. Where the label differs, the label value is held beside the field (`int_text_name_held`) and the finding says so |
| The issuer is held as printed (unique identities later) | `name_norm` removes footnote marks at the end and makes white-space runs one space. No case change, no legal-form stripping, no normalisation of names. "(fka ...)" and "(dba ...)" stay in the issuer |
| BCRED and HPS: `instrument_text` only from the text after " - " in the cell, otherwise empty | Their page rules have no instrument column and a `cut` at " - ". The label's instrument is never published there: `int_text_name_withheld` holds it |
| No pass mark for agreement | `int_text_name_agreement` reports the share; every disagreement is a held row and a finding. A fall of more than 2 points sets `changed` (a measurement; the 2 is a first setting, not calibrated) |
| `row_number` is its own part | `int_label_part` part `row_number`; never in the issuer, unless the page prints the number as part of the name (held: "Pikes Peak CLO 3") |
| Apollo's 733 brand pairs and industry list are a test set, not rules | The Apollo head is cut at the printed headings (`head_cut`). L8 tested the pairs and the list against that cut and listed the misses |
| Questions 3 to 7 and 9 of the plan: recommendations accepted | Cause `old_wrong` in the comparison (question 4); relabels and the 213 label-keyed corrections examined one by one in L8 (question 9) |
| From L0: three spread fields; a PIK margin over a reference rate is `pik_spread` | Built in L0 (rulings 5, 6 and 9 below) |

### Counts (full tables in baseline section 10.5; corrected by the final fix wave, baseline section 11)

Published positions: ONE basis, after corrections (controller ruling 34): 63,785. Of these, 63,725 have a printed row (the read's page basis)
and 60 do not: a correction made them published (Ares 10, Apollo 50; per fund in the table below). Every one of the 63,785 has an issuer
(N2 on this basis: 0 failures). 50 of those issuers (Apollo) are the whole label: an owner question (open item 11).

| Fund | Published after corrections | With a printed row | No printed row (how the name is given) |
|---|---|---|---|
| Ares | 21,201 | 21,191 | 10 (8 issuer and instrument from a correction, no label read; 2 label read by the rule, the label typo "Cehntric", equal to production) |
| BCRED | 15,531 | 15,531 | 0 |
| Blue Owl | 10,527 | 10,527 | 0 |
| Apollo | 8,084 | 8,034 | 50 (whole label as issuer, 28 labels; 49 with no instrument, 1 instrument from a correction) |
| HPS | 8,442 | 8,442 | 0 |
| Total | 63,785 | 63,725 | 60 |

The agreement figures below are on the 63,725 positions with a printed row (agreement needs a page value).

| Fund | Issuer agree % | Instrument agree % | Issuer differ | Instrument differ |
|---|---|---|---|---|
| Ares | 96.82 | 98.45 | 673 | 328 |
| BCRED | 99.20 (shared cut: see note) | 99.32 (1,801 positions have a cell instrument; shared cut) | 124 | 12 |
| Blue Owl | 99.25 | 99.89 | 79 | 12 |
| Apollo | 94.58 (head cut at the printed headings: see note) | 83.25 (1,036 of the 1,312 differences are punctuation only, 800 of them a label en dash against a page hyphen) | 435 | 1,312 |
| HPS | 99.30 (shared cut) | 98.32 (307 positions; shared cut) | 59 | 5 |

Notes on the table. Shared cut (ruling 22): in BCRED and HPS the page and the label cut at " - " with the same instrument-word guard, so where
both cut, their agreement checks one heuristic against itself and proves less than in the other funds. Apollo's head cut (ruling 3): the label's
head is cut at the headings printed above the position, so Apollo's `checked` issuers are not independent of the page; the cut point came from it.
The en dash: the label prints an en dash where the page prints a hyphen; the read keeps both as printed and the difference is a disagreement,
classified `punctuation_only`, not excused (`q_lf_a2_instrument_diff.sql`).

| Count | Value |
|---|---|
| Held rows | 6,038 (was 5,631): N4 issuer 1,370, N5 instrument 1,669, N6 2,706 (was 2,299: +407 Ares rows whose facts are all zero and whose fair value is not above zero, ruling 29a), N7 113, N9 180 |
| Findings | read: 39 (N4 19, N5 10, N6 4, N7 5, N9 1; unchanged, the 407 fall in an existing N6 finding); corrected basis: 1 (`whole_label_no_page_row`, Apollo, 50 positions) |
| Withheld label instruments | 11 (BCRED 2, HPS 9) |
| Refused cuts (tail held) | 59 positions (BCRED 22, HPS 37) |
| Labels no rule reads (published after corrections) | 285 (was 235 on the page basis): Ares 35, BCRED 1, Blue Owl 5, Apollo 239 (80 head_not_cut, 50 head_not_cut_no_page_row, 94 head_brand_not_found, 10 no_fit, 5 part_spans_decoration), HPS 5 |
| Name corrections | 629: reproduced by the read (consistency) 549: 49 with label agreement, 500 on untested page reads only (430 where the label differs, 70 page only); production still applies them, nothing deleted. Applied 78 (instrument reasons: page_rule_gives_no_instrument 24), rejected 2 |
| Against production (`cmp_name`, 60,737 positions) | `old_wrong` 38 (BCRED 33, Blue Owl 5); `production_cuts_where_page_rule_refuses` 59 positions; `not_yet_explained` 8; `warehouse_whole_label_no_page_row` 99 rows (50 issuer, 49 instrument; was `malformed_label`, same rows); the rest are conventions and kept decorations, each with a cause |
| N1, N2, N3 | 0 failures each; one test each, warn, ceiling 0 (ruling 35). N2 is tested on the 63,785 published after corrections |

### The residue run (task L6)

Run `2026-11-27_labels_run1`, controller, 2026-11-28: 8 units, 16 requests (options forward and reversed), 40,870 tokens in, 19,378 out, 0.28 USD.
Verdicts: accepted by check 0; `conflicts_with_accepted` 2 (two Blue Owl units, 5 positions); `page_disagrees` 4; `rebuild_fails` 1; `cannot_tell` 1. Nothing was
written to a wrapper. Files: `warehouse/text_runs/2026-11-27_labels_run1/` (`verdicts.tsv`, `owner_acceptance.md`).

### Rulings made without the owner, with the cost if wrong

Group A: rulings that change a published value or what is held.

- Ruling 5. A PIK number printed beside a cash margin on a row with a reference rate (152 rows, Blue Owl and Apollo) is also the PIK spread; `spread` is cash plus PIK; `pik_rate` stays as read. Cost if wrong: 152 totals overstate the margin by the PIK number. Both legs stay visible.
- Ruling 6. "(incl. #% PIK)" on a printed margin (BCRED 2, Apollo 8, HPS 525): `spread` is the printed margin, `pik_spread` the PIK number, `spread_cash` the difference, grade untested. Cost if wrong (the "incl." belongs to the all-in rate): 535 cash margins are understated.
- Ruling 9. On a row held for a negative cash margin, `pik_spread` is held too. Cost if wrong: 4 Apollo PIK margins are missing; they are listed as held.
- Ruling 11. `int_label` reads the page's own-row text cells only to refuse a trailing number the page also prints (7 contexts of one fund). Cost if wrong: 7 names keep or lose a digit; they are listed.
- Ruling 18. In the " - " funds the page cut reads the cell alone, not the label. A refused cut keeps the tail beside the field. Cost if wrong: up to 229 rows take a cut the label does not confirm; each is an N4 or N5 row.
- Ruling 19. Where a page rule has no instrument column, the label's instrument is held, never published. Cost if wrong: 11 rows lose an instrument text the label had.
- Ruling 20. The Apollo labels that lost their head are fixed in the label split, not listed as page-against-label findings. Where no stated rule fixes one, the label is unparsed. Cost if wrong: 94 Apollo labels give a weaker check until the owner decides.
- Ruling 22. The dash label rules of BCRED and HPS get the same instrument-word guard as the page cut. Cost if wrong: page and label share one heuristic, so agreement there proves less.
- Ruling 30. Applied name corrections get distinct reasons: `label_text_over_page` (0 rows) and `page_rule_gives_no_instrument` (24). The owner is asked to retire the first class and keep the second. Cost if wrong: until the owner rules, 7 positions show the label's spelling over the printed one.
- Ruling 34 (final fix wave). Names have ONE published basis, after corrections (63,785). A position a correction made published with no printed row is read from the label and from corrections only (status `no_page_row`); where its label is unparsed the whole label stays as the issuer (an untested reading is preferred to a missing one), counted in the unparsed ceilings, a finding of its own and a listing, and put to the owner. Cost if wrong: 50 positions of one fund show a whole label as issuer until the owner rules; now visible in every count.
- Ruling 29a (closed in the final fix wave). An N6 row whose facts are all zero and whose fair value is not above zero fails N6 (listed with the possibly unfunded rows), no longer passes: Ares 41 to 448 failures. Cost if wrong: 407 funded loans with a tagged zero are listed for a person; no value changes.

Group B: rulings on rules and checks.

- Ruling 1. The default rule applies only where no fund rule covers the label's date and format. Cost if wrong: a label could match a fund rule and the default and be counted twice; a test would show it.
- Ruling 2. `unparsed` means a fund rule covers the date and the label does not fit it. Such a label still gets the whole label as its issuer, grade untested. Cost if wrong: some issuers carry instrument text until the residue is handled (285 published positions after corrections; 235 with a printed row).
- Ruling 3. L3 reads `int_position_heading` directly for Apollo's cut points. Cost if wrong: a heading miss shows as N9. This is an exception to the label side's independence from the page: Apollo's `checked` issuer figures rest on a cut point the page gave (pytest `test_label_side_reads_the_page_only_where_a_ruling_allows` allows exactly this read).
- Rulings 4, 28 and 35. N1 to N3 run as warnings with ceiling 0; none blocks. Ruling 35 (final fix wave): one test per hard constraint; the duplicate N1 test `int_label_part_rebuild`, which in fact errored above 0 (so N1 did block until then), is removed. Cost if wrong: a build passes with a rebuild failure; the count is in the reports.
- Ruling 13. The row number, the affiliation text and the marker belong to `int_label` alone. A `label_split` pattern is matched to the core text and has no group for them. Cost if wrong: a row number `int_label` misses stays in the issuer; N4 lists it.
- Ruling 14. The whole-or-dash rules of BCRED and HPS cannot detect a format change by themselves; the page comparison and the agreement drop do. Cost if wrong: a format change shows one step later. Amended by ruling 22.
- Ruling 24. The two rules the first reading accepted were not written to wrappers (accepting a name pattern is the owner's). Cost: 5 Blue Owl positions stay unparsed on the label side.
- Ruling 25 (wording amended by ruling 35). Recommendation: do not accept the Blue Owl double-space rule; it reads an artifact of our own cut, not the filing's format. The doubled space in the core is KEPT by design (the core maps back to label positions); the earlier promise to collapse it is withdrawn. Cost: the same 5 positions.
- Ruling 26. The would-break count leaves out the labels of other proposable units of the same fund; such a pair is caught by `conflicts_with_accepted`, which the owner resolves by naming one unit. Cost if wrong: a rule could be accepted that also fits an unrelated unparsed unit; the conflict rung and the owner's naming stand between that and a wrapper.
- Ruling 27. N6 and N7 read the instrument text only; the instrument kind from headings is slice C. Cost: N6 and N7 say almost nothing about the two funds with no instrument column until slice C.
- Ruling 31. Where production cuts a cell the page rule refused to cut, the cause is neutral (`production_cuts_where_page_rule_refuses`), not `old_wrong`. Cost: `old_wrong` is lower by 59 and the owner's list is longer by the same.
- Final fix wave, implementer rulings (each in the fix report `.superpowers/sdd/2026-11-26-text-slice-l-plan/final-fix-report.md`): (a) the read is unchanged and the corrected basis is applied in `int_name_corrected` and three new models after it, because the read may not see corrections; the residue worklist therefore cannot list the 50 whole-label positions, so `int_name_corrected_listing` lists them in the worklist's columns and key form (read the two together). Cost if wrong: a reader of `int_text_name_worklist` alone misses one listing unit. (b) A correction applied on a position with no printed row keeps status `corrected` (its correction id and reason stay) and `has_page_row` false says it has no printed row; `no_page_row` is the status where no correction applied. Cost if wrong: a filter on status alone misses the 8 + 1 corrected rows of such positions. (c) N2 is tested on the corrected basis only; the read's own N2 row (page basis) stays and feeds the held and finding models. (d) `cmp_name`'s renamed cause tests only this layer's side (no printed row, whole-label issuer), not production's value. (e) The known-wrong "Emerald JV LP" case sits in `tests/int_label_split_cases.sql`, not in the wrapper rule's cases: changing the cases changes the rule id, and with it the unit keys of the 2026-11-27 residue run. (f) N3's equality for a column instrument compares with the cell as the page rule reads it (footnote mark at the end removed, white space collapsed). Cost if wrong for (c) to (f): none measured; every count is unchanged except as listed.

Implementer rulings that change a value or a rule: the page cut and the label cut take the last separator (18 cells of one fund have two, owner item 2);
`tail_is_name` refuses a tail that ends in a legal form or has a closing bracket with no opening one (an instrument that ends "LP" is refused and held);
the head cut's `not_a_name` word list decides whether a brand heading is cut off (6 known over-cut issuers, listed); an accepted residue rule would be
dated from the first to the last report date of its unit (no carry-forward without a new run); a corrected text is normalised as the read writes a name (0 of 629 changed);
the read collapses runs of spaces (owner item 1); `int_name_corrected` is its own model, not rows of `int_field_corrected`.

Process rulings (one line): reviewers read while the next implementer builds; fix rounds wait for the build in progress; the others are in the ledger
`.superpowers/sdd/2026-11-26-text-slice-l-plan/progress.md` (rulings 7, 8, 10, 12, 15, 16, 17, 21, 23, 29, 32).

### Open for the owner, in order

1. White space. The read collapses runs of spaces in names (112 label values, 0 page values). The owner said "as printed". Kept. CONFIRMED by the owner 2026-11-28 (in session): collapse them.
2. Two separators in one cell. The page and label cut at the last one (18 cells of one fund). Please confirm.
3. 179 Apollo labels of positions with a printed row (80 `head_not_cut`, 94 `head_brand_not_found`, 5 `part_spans_decoration`) get no proposal by design; fixing them is a change to that fund's rule. Recommendation: leave them unparsed and listed; the page leads. (The 50 Apollo positions with no printed row are item 11: there the page cannot lead.)
4. The residue run: 0 accepted by check; two Blue Owl units are `conflicts_with_accepted`. Recommendation: accept neither (`warehouse/text_runs/2026-11-27_labels_run1/owner_acceptance.md`).
5. N1 to N3 (counts 0, 0, 0; one test each, warn, ceiling 0): may they block from the next slice? Caveats: N1 is true by construction except for the gap check; N2 is tested on the 63,785 positions published after corrections and passes in the CI fixture too, but 50 of its passes are whole labels (item 11); N3 checks origins only: the issuer's row and schedule, and that the instrument is in the position's own row (equal to a cell for a column instrument; for a cut that is true by construction).
6. Corrections. 7 corrections of one fund put the label's spelling over the printed page (recommend retire). 24 instrument corrections supply an instrument where the page rule gives none (recommend keep). 549 of 629 name corrections are reproduced by the read (consistency): 49 with label agreement, 500 on untested page reads only (`docs/l8_reproduced_name_corrections.csv`, columns read_grade and read_status). That is not a reason to retire them: production still applies them, and another quarter would have to show the read still gives the value. Nothing is deleted.
7. 59 positions where production cuts a cell that the page rule refuses to cut (BCRED 22, HPS 37). Which side is right is a question on the page rule's guard.
8. From L0: `pik_rate` on rows where the PIK number is read as a PIK margin (ruling 5) stays as read; the 848 "(incl.)" on the all-in rate are left unchanged.
9. Slice A's recommendation (do not fold the earlier label grammar in as a source of values) is still marked as waiting for the owner in the text plan.
10. Nothing is pushed. The branch is local past `origin` at `a06df921`.
11. (Final fix wave.) 50 Apollo positions that a correction made published have no printed row, and their labels cannot be cut at headings, so the issuer is the whole label (for example "Chemicals Heubach SK Neptune Husky Group Sarl  First Lien Secured Debt - Term Loan Interest Rate 10.75% Maturity Date 01/03/2029"), graded untested. Choose: publish the whole label (today's state, owner 2026-11-26: an untested reading is preferred to a missing one), or leave the name empty until that fund's rule is changed to read these labels. Listed: `int_name_corrected_finding`, `int_name_corrected_listing`, `tests/baseline_int_name_corrected_whole_label_no_page_row.sql`.
12. (Final fix wave.) 8 Ares positions (added rows) take their name only from a correction: no printed row and no label read. Their issuer and instrument are the corrections' values (status `corrected`, `has_page_row` false). Nothing in this layer can check them against the filing. Keep as they are, or ask for a check.

### Owner answers on the list above (2026-11-28, in session)

Recorded only; nothing below is built yet, and no correction store was changed.

- Item 1 (white space): confirmed, collapse.
- Item 2 (two separators in one cell): confirmed 2026-11-29, keep the cut at the last one (the 18 cells are 5 texts of one issuer family, "Box Co-Invest Blocker, LLC - (BP Alpha Holdings, L.P.) - Class A Units").
- Item 3 (179 Apollo labels): approved as recommended, leave them unparsed and listed.
- Item 4 (residue run): approved, accept neither Blue Owl rule.
- Item 5 (N1 to N3): approved, they may block from the next slice. To build in slice C; the caveats in item 5 stand.
  - Item 5: built in slice C task C1 (commit `2575bb2b`; N3 issuer-side cases added in the C1 fix round, see the C1 section of `baseline_text_class_2026-11-29.md`): N1, N2 and N3 are now severity error above 0, in the full build and the CI fixture.
- Item 6 (corrections): approved, retire the 7 corrections of one fund that put the label's spelling over the page, keep the 24 that supply an instrument. The stores are production's (`data/`); retiring them is a production change, not made here.
- Item 8 (L0 spread readings, rulings 5 and 6): approved as built.
- Item 9 (slice A): approved, the earlier label grammar is not folded in as a source of values.
- Item 10 (push): approved; pushed to `origin/warehouse-text-spec` (pull request 23 into `dev`) on 2026-11-28.
- Still open, being investigated at the owner's request (reports under `scratch/2026-11-28_owner_q/`): item 2 (two separators, the owner asked for examples), item 7 (the 59 refused cuts, one by one), item 11 (why the 50 positions have no printed row), item 12 (the 8 names from a correction, to be checked against the filing), and the agreement with production with the causes of the residual.

### Not done

(Rewritten by the final fix wave. The parked minors it closed are listed under "After the final review"; what follows is what is still not
done, and the limits it records rather than fixes.)

Not done:
- The label rule of the head format is not changed for the 179 Apollo labels (open item 3), nor for the 50 whole-label positions with no printed row (open item 11).
- L5 minors: (a) the withheld count per quarter is not shown beside the agree and differ figures of `int_text_name_agreement` (11 rows over all quarters); (b) the `changed` signal is silent on a quarter end that is not a month end.
- L6 minors: (a) a unit already in the frozen record cannot be upgraded except through `--replace`; (b) the same-text exclusion may leave out a non-proposable unparsed label equal to a sibling core; (d) only the forward pattern of a proposal is written.
- L1 and L0 minors: stale prose after ruling 10, an uncited `q_l0s_` file, long rows in a few yml files.
- Review history (corrected): task L9's fix round had a scoped re-review (ledger `progress.md`, the line after ruling 33's task L9 entries), which carried two items to this wave (the basis, N1; `malformed_label`, N2), both closed here. Task L8's fix round (ruling 32) and task L10 (ruling 33) had no review of their own; the final whole-branch review read them.
- Three implementations of the dash cut remain (`int_page_name_cell`, macro `label_dash_cut`, the loader's `_source_cut`); they share one guard definition, not one code path. Noted by the final review for later.
- From the re-check of the final fix wave (2026-11-28, read-only, `final-rereview.md` in the same workspace folder; all ten fix items confirmed, eight handoff numbers matched the database): three minors left open. (a) The 8 Ares positions whose name comes only from a correction have no listing or finding; only the column `has_page_row` marks them (open item 12). (b) No pytest names the three models after `int_name_corrected`; they are covered indirectly because each reads it. (c) The label-side independence pytest checks a fixed list of label models; a new label model must be added to it by hand.
- Rate finding ids across two builds: the fixture has no rate text rule.
- Stability of raw labels across quarters has never been measured.
- No change to production, `pipeline/`, `data/` or `AGENTS.md`.

Limits (recorded, not fixed; final review section 5):
- Ruling 17(b): Ares labels with an ordinal or lien code after the comma (", 1st", ", 2L"): measured 0 in any quarter (`q_lf_b2_ordinal.sql`). The guard "an instrument does not start with a digit" stays; if such labels appear they are unparsed whole-label issuers and the page comparison lists them.
- Ruling 17(c): Blue Owl's comma rule cuts only where the text after the comma is a listed instrument phrase, alone or followed by text that ENDS in an instrument noun; a real instrument that ends in another word is not cut (label side only; the page leads).
- Ruling 17(d): the reason `old_cut_inside_a_count` is looser than its name: it needs a count in the core and in the new instrument and a different issuer, not that the old cut fell inside that count.
- Ruling 23 D2: each known-wrong case states its reason in the case's comment; there is no count ceiling on them beyond `baseline_max.int_text_name_known_wrong_case` (1, head cut) and the case tests.
- Ruling 32: the class `label_text_over_page` keeps 0 rows; the 7 candidate rows stay an owner list (open item 6), not a class.
- Task 8: a typed correction is normalised before it is stored (marks at the end removed, white space collapsed); `l8_export_list.py` writes any file inside `warehouse/docs`; the screen's conflict key does not strip marks.
- Ares carried issuers: 368 differ from the label (82 of kind `different`). Listed under N4 and N8, not adjudicated: a wrong carry cannot be excluded.
- `int_label`'s check that the page prints a trailing number uses its own bracket pattern: a third footnote definition, with narrow use.
- Rulings 16(b) and 25: the core keeps a doubled space where a cut leaves one (by design; it maps back to label positions). Measured (`q_lf_b3_double_space.sql`): doubled spaces made by a cut, Blue Owl 5 published cores (the affiliation cut) and Apollo 7,721 (the marker cut); a further 44 HPS cores and 5 Blue Owl cores have the doubled space in the filed label itself. No published value carries one (read 0, corrected 0); 145 held values do. (The earlier record, "Blue Owl 10, HPS 44 left by the affiliation cut", misattributed them.)
- The L6 residue machinery (11 models, freeze and conflict rungs) accepted nothing in its one run. Keep it; do not extend it before it has accepted a rule.

### Next

Slice C (class and lien). It opens with the 893 Ares preferred-dividend rows (is a PIK dividend an all-in rate?) and the decision on N1 to N3 (open item 5). N6 and N7 are near-blind for the two
funds with no instrument column until slice C reads the headings. Then I (industry), F (footnotes). Plan: `2026-11-26-text-plan.md`.

### After the final review

**What the review found** (`.superpowers/sdd/2026-11-26-text-slice-l-plan/final-review.md`, 2026-11-28, read-only): ready after a fix wave.
One wrong value: 50 Apollo positions published only after corrections showed the whole label as issuer, and no check saw them, because the
name models used the page's published basis (63,725) while the corrected layer and `cmp_name` used the basis after corrections (63,785) (F1).
Three overstatements: N1 already blocked the build through a duplicate test, and N1 to N3 were each tested twice (F2); no pytest checked the
label side's independence from the page (F3); "549 retirable" when only 49 rest on a checked read (F4). Records: the double-space attribution
(F5), no caveat beside the shared-cut and Apollo instrument figures (F6), an incomplete and partly wrong "Not done" (F7), stale numbers (F8).

**What the wave changed** (controller rulings 34 and 35; detail in baseline section 11 and the fix report
`.superpowers/sdd/2026-11-26-text-slice-l-plan/final-fix-report.md`):
1. One published basis for names, after corrections. `int_name_corrected` gains `has_page_row` and status `no_page_row`, with an explicit row
   for both fields of each such position; three models after it: `int_name_corrected_constraint` (N2 on that basis, and the flag
   `whole_label_no_page_row`), `int_name_corrected_finding`, `int_name_corrected_listing`. The read itself is unchanged.
2. The 50 whole-label issuers stay as values but are counted (unparsed ceilings per fund and reason, 235 to 285; a baseline test, 50), are a
   finding and a listing, and are an owner question (open item 11). `cmp_name`'s `malformed_label` is renamed
   `warehouse_whole_label_no_page_row` and tests exactly that (same 99 rows).
3. One test per hard constraint, warn, ceiling 0: `int_text_name_constraint_n1`, `int_name_corrected_n2`, `int_text_name_constraint_n3`.
   Removed: `int_label_part_rebuild` (it errored above 0), `int_text_name_issuer_every_position`, `int_page_name_carry_source`,
   `int_text_name_constraint_n2`. Case tests kept and added (`int_label_part_rebuild_cases`, `int_text_name_constraint_cases`, unit test
   `int_name_corrected_constraint_cases`).
4. Pytest `test_label_side_reads_the_page_only_where_a_ruling_allows` with an allow-list per label model and a toy graph that bites.
5. N6 (ruling 29a): all-zero facts with fair value not above zero fail (Ares 41 to 448; held 5,631 to 6,038; findings unchanged at 39).
6. N3 (ruling 29b): a column instrument must equal a cell of its row; a cut is contained, true by construction (0 of 41,831 fail either way).
7. N3 header numbers (63,724 pass, 1 not applicable); loader notes 12 and 13; the `outcome_key` note on the 2 rejected applications.
8. `old_dash_cut_new_guard_refuses` split: BCRED 13 no instrument word + 271 tail is a name, HPS 95 no instrument word; known-wrong case
   "AGI Group Holdings LP - A2 Units Emerald JV LP" (229 such contexts, all unpublished, 0 published).
9. Records: "retirable" dropped (the list is now `docs/l8_reproduced_name_corrections.csv` with the read's grade and status); 16(b)
   attribution corrected; shared-cut and en-dash notes beside the agreement table; "Not done" rewritten; 17(b) measured 0.
10. Mechanical: the pipe literal in `macros/label_parts.sql` (the cut now ends at the seed pattern's own lead); literal "\n" in two test
    headers and one pytest; the lost newline in `int_label_outcome_complete.sql`; a fund name in `q_l6_ladder_check.sql`; the two skipped
    funds named with counts in the old-against-new test header (51,411 and 7,929 contexts). Task 6(e) (partial rebuild) is covered by the
    full build below.

**Final test lines** (2026-11-28, on the code commit `3548b5cd`; only records changed after it): full build (`--threads 2`)
`PASS=1421 WARN=139 ERROR=0 TOTAL=1560` (was 1407/138/0/1545; the one new warning is `baseline_int_name_corrected_whole_label_no_page_row`, 50);
`warehouse/pytests` 380 passed (was 378); CI fixture build `PASS=986 WARN=5 ERROR=0 TOTAL=991` (was 972/5/0/977), unit step `PASS=106`, second
build `PASS=66`, three name finding ids identical across two builds.

**What remains:** open items 1 to 12 above (owner), "Not done" and its limits. Agreement with the page, the label, production or a correction
is consistency, not correctness; no page was read by a person.

### After the owner fixes (task L11 part A, 2026-11-29)

Four rule changes and one check, owner go 2026-11-28; account and every old -> new count in `baseline_text_label_2026-11-27.md` section 12. Commits `ab003665` (A1),
`ad42a1b8` (A2), `e1c7a4a5` (A3), `8d58335e` (A4); local, not pushed.

- A1 bracket guard: `A (B - Class A Units)` is issuer `A (B)`, instrument `Class A Units`; `bracket_moved` marks the row. 22 BCRED positions move from refused to cut
  (refused cuts 59 -> 37); `cmp_name` puts them under `convention`.
- A2 Ares pipe rule: the comma before the pipe is a separator, not the issuer's. 119 label issuers; Ares issuer page against label differ 673 -> 556.
- A3 asterisk: a trailing `*` is a footnote mark (seed `page_name_mark_pattern`). 30 Blue Owl page issuers; differ 79 -> 49.
- A4 Apollo rate text starts at a rate token as well as at "Interest Rate": 170 label instruments; Apollo instrument differ 1,312 -> 1,184; 2 labels stay. (Corrected in fix round 1: 34 published label instruments also kept the heading word "Interest" before the rate token, 24 of them differing; fixed there, differ 1,184 -> 1,165.)
- A5 (check only): the 19 BCRED issuers of 2022-09-30 are a filer-side label shifted by one printed row (14 of them) or other differences (5); our page read places all six
  facts of each context in the printed row it names. Up to 44 positions over 19 fund quarters could show the same pattern. Nothing fixed.
- Rule ids changed: Ares pipe, BCRED, HPS and Apollo label rules; BCRED and HPS label_source rules. Finding ids changed for Ares N4/N5 and Apollo N4/N5/N9 (list in
  section 12.6); three units of the frozen residue run changed key.
- Ceilings moved (old -> new): `int_page_name_cell_cut_refused` 59 -> 37; old/new BCRED tail_is_name 271 -> 229 (+ `old_cut_unbalanced_bracket` 42), Ares `old_pipe_cut_keeps_comma` 119,
  Apollo `old_instrument_keeps_rate_text_no_heading` 170; `cmp_name_max` BCRED issuer convention 89 -> 111 and both `production_cuts_where_page_rule_refuses` 22 -> 0, BCRED
  instrument convention 0 -> 22, Blue Owl issuer convention 121 -> 95, Apollo instrument keeps_rate_text 6,823 -> 6,837 and keeps_label 17 -> 3.
- Not done: 22 Apollo label issuers still keep a trailing comma (the same shape as A2, not on the list); 2 Apollo labels with no space before the rate token. (Fix round 1: the 22 Apollo and 23 BCRED trailing commas are fixed, ruling 39; the 2 no-space labels stay.)
- Test lines: Full build (`--threads 2`) `PASS=1421 WARN=139 ERROR=0 TOTAL=1560` (unchanged from the final fix wave; the moved ceilings are in sections 12.1 to 12.4); `warehouse/pytests` 386 passed (was 380: six new cases in `test_label_source_rules.py`); CI fixture build `PASS=986 WARN=5 ERROR=0 TOTAL=991`, unit step `PASS=106`, second build `PASS=66`, three name finding ids identical across two builds (all as before). The unit tests gained cases inside existing tests (bracket guard, asterisk), so the counts did not change.
- These counts are consistency between readings, not correctness. No page was read by a person.

**Part B (task L11, 2026-11-29): page placement after corrections.** Account and every old -> new count in `baseline_text_label_2026-11-27.md` section 12.9.
Local, not pushed.

- The page read from one printed row is now macro `page_name_read`, called by `int_page_name_cell` (unchanged row for row: 63,725 rows, 0 in either `except
  all`) and by the new model `int_name_corrected_page_cell`, which sits after corrections beside `int_name_corrected`. The read has no path to it (pytest).
- The 60 positions a correction made published (Apollo 50, Ares 10) are all placed on one printed row from the facts of their own context (Apollo 6 by fair
  value, 44 by the other facts; Ares 10 by fair value); 0 not placed. The 20 Apollo blank issuer cells take the carried issuer; all 20 are contained in their
  label (consistency).
- `int_name_corrected`: `has_page_row` true for the 60, `page_row_found_by` (`read`, `after_corrections`), status `page_row_after_corrections`, the page value
  graded untested; a typed correction still wins and the page value stays beside it. The 8 Ares corrected names: issuer 8 of 8 agree with the printed row;
  instrument 4 of 8 (4 differ only by the loan ordinal " 2" or " 3" the page does not print).
- Updates to the counts above (old -> new): positions with no printed row 60 -> 0 (open item 11's 50 whole-label issuers 50 -> 0: each now has the printed
  issuer; open item 12's 8 names can now be checked against the printed row, see the line above); corrected-basis findings 1 (whole label, 50) -> 3 (N4
  _corrected: Apollo 35 + 15, the unparsed labels compared whole as the read compares them; Ares 2, the label typos "Cehntric" and "gSunrun"); listing 1 unit
  (50) -> 1 unit of a new kind (the same 50 unparsed labels, now on a row found after corrections); `cmp_name` `warehouse_whole_label_no_page_row` 99 rows -> 0
  (Apollo issuer: 49 equal, 1 not_yet_explained; Apollo instrument: 27 equal, 4 convention, 17 production_instrument_keeps_label_tail, 2 not_yet_explained;
  Ares issuer production_keeps_label 140 -> 142). Unparsed labels stay 285 (the 50 move from `head_not_cut_no_page_row` to
  `head_not_cut_page_row_after_corrections`). N2 on the corrected basis stays 0.
- No rule, rule id, read finding id or residue unit key changed. CI fixture: c-27 and c-91 are placed after corrections (`name_no_page_row_max` 2 -> 0); c-27's
  label instrument is now withheld (its page rule has no instrument column, ruling 19).
- Test lines after part B: full build `PASS=1430 WARN=138 ERROR=0 TOTAL=1568`; `warehouse/pytests` 389 passed; CI fixture `PASS=994 WARN=5 ERROR=0 TOTAL=999`, unit step `PASS=107`, second build `PASS=66`, three name finding ids identical.
- These counts are consistency between readings, not correctness. No page was read by a person.

**Fix round 1 (task L11, 2026-11-29, after the joint review of parts A and B).** Account and every old -> new in `baseline_text_label_2026-11-27.md`
section 12.11. Local, not pushed. No published name value changed.

- I1: the Apollo label rate text also starts at the bare heading word "Interest" when a rate token follows; Apollo instrument differ 1,184 -> 1,165.
  12 published label instruments still end in "Interest" (10 "Membership Interest", correct; 2 filer artifacts: `Delayed DrawInterest`, `Interest
  Interest Rate`).
- Ruling 39: the comma that ends a label core is the separator's (BCRED 23 and Apollo 22 label issuers, now 0); label side only.
- Ruling 38: where the label is unparsed (its value is the whole-label fallback), the read's pair is `not_compared` and N4/N5/N8 are not applicable with
  reason `label_unparsed_listed`, on both bases. 235 read N4 rows (Blue Owl 5, BCRED 1, Apollo 189, Ares 35, HPS 5), 85 N8 rows, 50 corrected N4 rows.
  Held rows 5,763 -> 5,481; read findings 38 -> 31; corrected-basis findings 3 -> 1 (Ares, the label typos). The agreement table's differ counts fall by
  the same rows (a change of definition, not better agreement; new column `not_compared`). 15 issuers equal to their whole label lose `checked`.
- Rule ids: BCRED and Apollo label_split rules changed id again; their finding ids and the read's worklist unit keys follow (listed in 12.11).
- Minors done: M1, M2 (the narrower guard's case is a known wrong CUT, not a refusal as the review expected; 0 in the data), M5, M7, M9, M10, M12. M6
  skipped (needs a new fixture context and expectations in several tests).

Owner item (from the review; no change made): two Apollo printed instruments that production and, once, the label read otherwise (cmp_name
`not_yet_explained`):

| Quarter, row | Page cell (instrument column) | Label | Production |
|---|---|---|---|
| 2023-03-31, 468 (issuer carried from 467 `PPL Equity LP`) | `Preferred Equity - Equity Unit` (50,000 shares, cost 50, FV dash) | `... Investment PPL Equity LP Type Preferred Equity - Preferred Unit` | `Preferred Equity - Preferred Unit` |
| 2025-06-30, 1369 (issuer carried from 1368) | `Common Equity - Equity Unit` (50,000 shares, cost and FV dash) | `... PPL Equity LP Investment Type Preferred Equity - Equity Unit` | `Preferred Equity - Equity Unit` |

The page read returns what the printed cells hold; 2025-09-30 row 411 prints `Common Equity - Equity Unit` and its label agrees. Which is right is the
owner's call; no person read the page.

Not done for L11 (recorded): M3 the Ares pipe rule declares "," a separator for the whole label, so N1 accepts a comma in any gap of an Ares pipe label
(a small weakening of the rebuild check, accepted); BCRED now declares "," the same way (ruling 39). M13 four `q_l11b_*` proofs (and the `q_l11f_*`
before/after queries) read untracked scratch snapshots and cannot be re-run once scratch is cleared. M14 the part B commits carry the Opus trailer, not
the required `Claude Fable 5.2` line; the A3 commit alone fails the fund-name pytest. The narrower bracket guard lets an unbalanced cut through for a
tail with an inner bracket (M2; 0 in the data). The 2 Apollo labels with no space before the rate token, the `DrawInterest` label and the doubled-label
rate text stay (M11). M6 (fixture `no_page_row` end to end) skipped.
- Fix round 1 test lines: full build `PASS=1431 WARN=138 ERROR=0 TOTAL=1569`; `warehouse/pytests` 390 passed; CI fixture `PASS=995 WARN=5 ERROR=0 TOTAL=1000`, unit step `PASS=107`, second build `PASS=66`, two name finding ids identical.
- Fewer findings after ruling 38 means fewer comparisons, not more agreement. Consistency, not correctness; no page was read by a person.

## State after text slice C (class, lien, type), 2026-11-30 - READ THIS FOR THE TEXT WORK

Branch `warehouse-text-slice-c`, off `dev` at `9f5156a0`. Plan `2026-11-29-text-slice-c-plan.md` (commits `a7471ae9`, `5fe64b88`), with its
owner answers and its change note of 2026-11-29. The slice ran from `477bfce3` (task C0) to the task C12 commits. Nothing is pushed: every commit is
local. Account of every task, with counts, the query behind each count and "what this cannot show": `baseline_text_class_2026-11-29.md`; its last
section "Final counts of slice C" re-measures everything below. Results at C12 (2026-11-30): full build (`--threads 2`) `PASS=1669 WARN=138 ERROR=0 TOTAL=1807`;
`warehouse/pytests` 449 passed; CI fixture build `PASS=1214 WARN=6 ERROR=0 TOTAL=1220`, unit step `PASS=121`, second build `PASS=74`, name,
class and constraint finding ids identical across two builds (2, 2, 2). WARN was 138 before the slice and is 138 after it (the same tests);
the fixture's six warnings are named in `ci/README.md`. Start of the slice: `PASS=1431 WARN=138 ERROR=0 TOTAL=1569`, 390 pytests, fixture
`PASS=995 WARN=5`. Final fix wave (rulings 45 to 50, 2026-11-30): full build `PASS=1667 WARN=140 ERROR=0 TOTAL=1807`, the two extra warnings
being the held and freshness ceilings that ruling 49's vocabulary change moved by one row each; the two vars were then set to the measured
counts and both tests pass (`PASS=2`). The controller then ran one full build on the final code commit `9d723dcb` (2026-11-30 04:01):
`PASS=1669 WARN=138 ERROR=0 TOTAL=1807`, measured. pytest 449; CI fixture unchanged
(`PASS=1214 WARN=6 ERROR=0 TOTAL=1220`, unit 121, second build 74, ids identical). Account: baseline subsection "Final fix wave".

**What this slice does not show.** First, how little of it is tested (`q_cf_6_one_source_share.sql`, every position published after
corrections). 98.4 pct of published categories (62,792 of 63,785), every published lien (53,026 of 53,026) and 98.0 pct of published
instrument types (23,154 of 23,616) rest on ONE printed source: the heading alone (BCRED, HPS), the cell alone (Ares, Apollo), or a cell's
child under a generic heading (`refined`: 10,699 categories, 9,963 of them Blue Owl; the published child rests on the cell alone, and
refined is agreement at the family level only). Graded `checked` (two page sources state the same value): 955 categories (1.5 pct: BCRED
341, Blue Owl 554, HPS 60), 327 types (Blue Owl only), no lien. Two page sources disagree on 38 categories (BCRED 32, HPS 6) and 135 types
(Blue Owl). So for ALL five funds almost every published class rests on one printed source; for Ares and Apollo there is not even a second
page source to compare on any position. (Corrected in the final fix wave, ruling 45: this paragraph said that only for Ares and Apollo
"nothing independent tests the class".) Slice C reads the class from texts one filer typed: the heading above the row, the instrument cell
and the label. Where two of them agree, that is consistency between two readings of the same filer's words, not correctness. Agreement with
production, or with a correction, is consistency too. The totals check that would have tested the class against a number the filer computed
separately (task C6) was taken out of the slice. The vocabulary (459 lines) was mapped
by an agent and re-read by a second agent; the owner has not read it. No page was read by a person. The LLM second reader (task C7) was run on
2026-11-30 (see "C7, the run" below): it found no mapping error, and it is a second model on the same words, not an independent source. A passing CI fixture shows the rules run as stated on invented rows, nothing about the five funds' data.

### What is built

Account of each task: `baseline_text_class_2026-11-29.md`, one section per task. What differs per fund is a `class_text` rule row in the
wrapper copies (loader version 14). No model holds a CIK or a fund name. Class values live in the seeds, except the cash-flag value and the
two issuer kinds (and `fund_interest`) written in the read macro and the roll-up and position models; they are global, not per fund.
(Corrected in the final fix wave, minor M2: this said no model holds "a class word".)

**Structure to know (final fix wave, ruling 48).** Through `int_correction_class` and `int_correction_application`, the class read
(`int_class_read_basis`) now sits upstream of the corrected amounts and names (`int_field_corrected`, `int_name_corrected`) and of
`cmp_amount` and `cmp_rate`. Values are not affected: those models take no class step. In `dbt build` a failing error test skips everything
downstream of its model, so `baseline_int_correction_class_outcomes` (on `int_correction_application`) and
`int_class_read_basis_not_a_correction_target` (on `int_class_read_basis`, `int_correction_class`) are now warnings, ceilings unchanged. The
other six tests of ruling 44 stay errors: checked from the lineage, a failure of theirs can skip only class and comparison models
(`int_class_text_coverage` and `int_class_text_screen` have no children; `int_class_position` feeds only `int_class_corrected`,
`int_class_value_candidate`, `int_field_classed` and `cmp_class`; `cmp_class` feeds nothing).
That sentence covers the tests of ruling 44 only. Other error tests still sit on `int_correction_class` and `int_class_read_basis`
(unique keys, accepted values, no class field left deferred). A failure of one of those DOES skip the corrected amounts and names in a
build. Controller ruling 51 keeps them as errors: they are invariants of the model, not counts of data, and a broken upstream model
should stop the layers below it. Cost: a defect in the class-correction model stops the amounts layer until it is fixed.

| Task | What | Models (grain) |
|---|---|---|
| C0 | Measurement only: vocabulary and heading inventories, existing rules, tagged subtotals, printed subtotal rows, the four row groups slice C should settle, the class corrections | none (queries `q_c0_*`, two inventory CSVs) |
| C1 | N1, N2, N3 (slice L) block the build: severity error, ceiling 0 (owner 2026-11-28, item 5) | tests only |
| C2 | The value lists and the roll-up to production's six class fields | seeds `class_category`, `class_lien`, `class_type`, `class_rollup`, `class_prod_value`; `int_class_rollup` (per rule), `int_class_rollup_resolved` (per combination of the lists and issuer kind) |
| C3 | The vocabulary: every printed instrument text and class-worded heading mapped once per fund (459 rules); generator and loader | `int_class_text_rule` (per rule), `int_class_text_coverage` (per fund, source, text), `int_class_text_screen` (per heading key), `int_class_text_conditional_unfired` (per position) |
| C4 | The read: the heading leads category and lien, the cell leads type, the label is a check, with a guarded label fallback | `int_text_class_source` (per position, source, field), `int_text_class_read` (per position and field), `int_text_class_held` (per held value), `int_text_class_finding` (per finding id), `int_text_class_agreement` (per fund, quarter, field), `int_class_corrected_page` (the read after corrections), `int_class_corrected_heading_rule` (per position) |
| C5 | Freshness: page against label across consecutive quarters, keyed on text; a listing only | `int_text_class_freshness` (per fund, quarter, kind, field, key text) |
| C6 | Fund-level totals: TAKEN OUT of the slice by the owner (2026-11-29); its own slice, to be planned | none |
| C7 | The LLM second reader: RUN 2026-11-30 on the owner's go (459 texts, 918 requests, 1.80 USD). A check only; no model, no seed, no flag built. Run folder `text_runs/2026-11-30_class_run1/` | none |
| C8 | Constraints K1 to K12 between the class and the numbers on the row (flags) | seed `class_constraint`; `int_text_class_constraint` (per position and constraint), `int_text_class_constraint_finding` (per finding id) |
| C9 | Class-dependent values as candidates, and a gate that applies nothing until the owner signs | seeds `class_value_rule`, `class_value_rule_signed` (empty); `int_class_value_candidate` (per position, field, candidate), `int_field_classed` (per row of `int_field_corrected`) |
| C10 | The 232 class corrections tested against the rolled-up read, then applied | `int_class_read_basis`, `int_correction_class` (per correction target), `int_class_position_read`, `int_class_position` (per position published after corrections), `int_class_corrected` (per position and production-schema field) |
| C11 | This layer's class against production, one cause per difference | seed `cmp_class_cause_value`; `cmp_class` (per position and field; not built in CI) |
| C12 | The CI fixture completed, the tests swept, the records | `warehouse/ci/`, `tests/ci_fixture_expected_class.sql`, `README.md` section "Class" |

### Owner decisions of 2026-11-29 and how each was built

| Decision | How it is built |
|---|---|
| Read what the filing prints (category, lien, type); map to production's schema afterwards | Four read fields with controlled lists (C2, C3, C4); production's six fields only through the roll-up seed `class_rollup` |
| Unitranche and last-out keep the printed value; rolled up to first lien only in the mapping | Lien values `unitranche` and `first_lien_last_out` exist; no row prints either today |
| The page leads; add a freshness check | The label is a check and a guarded fallback (ruling 16); C5 lists page and label drifting apart |
| Principal stays empty on equity; cost holds the amount invested | C9 rule R1 (four sub-rules), listed, not applied |
| An LLM second reader, as a check only, tested first | C7, run 2026-11-30. Result: it only agrees or restates open questions, so by the plan's adoption rule it is NOT adopted as a flag |
| N1 to N3 may block | C1: severity error, ceiling 0 |
| Question 1: the class heading leads for category and lien; the cell leads for type; every difference held and listed | Ruling 15, macro `class_text_read`; `int_text_class_held`, `int_text_class_finding` |
| Question 2: the owner reviews the three value lists; lists and roll-up are global seeds; a wrapper rule may use only listed values | Seeds `class_*`; tests `class_text_rule_values` and the loader. The owner has NOT yet read `c2_value_lists.md` |
| Question 3: the owner reads the vocabulary sheet (first 100 lines and every line that differs from production) | `c3_class_vocabulary.csv` and `.md`. NOT yet read |
| Questions 4 to 8 run on the recommendation; the paid run of C7 is confirmed before it starts | Q4 (preferred dividends): rule R3, listed, not applied. Q5: every C9 list waits for a signature. Q6: C7 not run. Q7 (debt claim on a fund vehicle): cell gives category and lien, the issuer kind the exposure (C2 choice 8). Q8 (CLO equity): category `structured_equity`; its amount is C9 rule R4 |
| Change of 2026-11-29: C6 (totals) leaves the slice | Not built. Discussion: `2026-11-29-totals-slice-discussion.md`. A value is `checked` only where two page sources agree (ruling 15) |

### Counts (full tables in baseline section "Final counts of slice C")

| Count | Value |
|---|---|
| Positions published after corrections | 63,785 (Ares 21,201, BCRED 15,531, Blue Owl 10,527, Apollo 8,084, HPS 8,442); every one has a category |
| Read by | the printed page 63,693; after corrections 92 (60 a correction made published, 32 whose instrument text a correction changed) |
| Resting on one printed source | category 98.4 pct, lien 100 pct, type 98.0 pct (the paragraph above; per fund in the baseline) |
| Graded checked (two page sources state the same value) | category 955 (BCRED 341, Blue Owl 554, HPS 60), type 327 (Blue Owl), lien 0 |
| Category where both page sources print a class | BCRED 955 positions (agree 341; refined 582, agreement at the family level only; differ 32), Blue Owl 10,517 (agree 554; refined 9,963), HPS 220 (agree 60; refined 154; differ 6); Ares and Apollo 0 (cell only). A refined value rests on the cell alone. (Corrected in the final fix wave: this row was labelled "compared" with no family-level qualification) |
| Label fallback published | category 9, lien 2, type 84 (63 of the types are revolver; was 85 before ruling 49) |
| Held rows, findings | 765 held rows, 74 findings (superseded section heading 451 rows, cell_differs_from_heading 173, label_differs 71, heading_conflict 60, label_contradicts_page 10; was 764 and 73 before ruling 49) |
| Freshness | 635 rows, 544 unique keys, 499 in the owner list (was 634, 543, 498 before ruling 49) |
| Constraints K1 to K12 | 2,954 failures (K1 2,688, of which Blue Owl 2,240 all with fair value not above zero; K4 202; K10 38; K5 19; K2 5; K6 2) |
| C9 candidates | 2,316 position-and-key pairs over 11 keys (a position can be under two rules), 4,329 rows; 0 signed, 0 applied |
| Class corrections | 232: reproduced 223 (49 by the default company), applied 1, already absent 2, not published 6 |
| Against production | 60,737 positions compared; 4,279 non-equal rows, each with one cause; not_yet_explained 99; page_sources_agree_production_differs 9 (named old_wrong, 11, before the final fix wave: 2 rows moved to equity_against_fund_issuer_kind, 1,156 -> 1,158); strict agreement 92.38 to 100 pct per fund and field |
| Vocabulary | 459 rules (Ares 186, BCRED 116, Blue Owl 80, Apollo 28, HPS 49), unmapped 0, dead 0, unsure 22 (21 since the owner rulings of 2026-11-30) |
| After the owner rulings of 2026-11-30 (53 to 57) | category checked 1,360 (was 955), agree 1,417; fund_interest 329 positions (was 42; 305 after ruling 56, +24 by ruling 57); K4 193 (was 202), K1 Ares 442 (was 448), K5 Ares 13 (was 19), K7 Ares 17 (was 0), constraint failures 2,950 (was 2,954); freshness 629 (was 635); held 789 and findings 76 (was 765 and 74: +24 lien_without_debt, ruling 57); C9 candidate rows 4,365 (was 4,329); published liens 53,002 (was 53,026); cmp_class non-equal rows 4,295 (was 4,279; 4,256 after ruling 56), not_yet_explained 115 (was 99); categories on one printed source 62,330 (97.7 pct, was 98.4) because 462 Blue Owl headings now agree with their cells. Detail: "Owner rulings of 2026-11-30" below and the baseline's last section |

### Controller rulings, with the cost if wrong

The ledger is `.superpowers/sdd/2026-11-29-text-slice-c-plan/progress.md`: rulings 1 to 50 (corrected in the final fix wave; this said "43
rulings": ruling 44 came after C12, rulings 45 to 50 with the final review). There is no ruling numbered 45 to 50 in the ledger text itself;
45 to 50 are written in `final-fix-list.md` in the same folder and the ledger points to them. The cost is as the ledger states it; where the
ledger gives none, that is said.

Group A: rulings that change a published value or what is held.

- Ruling 1. Class from headings is read from the heading TEXT at any level (the nearest class-bearing heading wins; two that differ are listed),
  not by a per-level role rule; there is no `class_heading` rule kind. Cost: a heading text that is a class section in one quarter and something
  else in another for the same fund needs a dated rule (rules are dated, so supported).
- Ruling 3. An ambiguous text maps only what it states; the empty field is decided by the class heading; a rule may be conditional on the
  heading's category. Cost: a more complex rule kind.
- Ruling 4. `debt_security` is a bond, note or certificate that is not a loan (17 certificate positions had no category). Cost: none measured.
- Ruling 5. `loan` where the page says loan; `debt_unspecified` where it says debt without loan, bond or note. Cost: none.
- Ruling 8. The three unspecified categories are parents; heading parent and cell child publish the child, counted as agreement. Cost: a wrong
  child under a right parent is not flagged by this check.
- Ruling 9. The heading "Equity and other" maps to `equity_unspecified`. Cost: a non-equity row under that heading is equity until its cell says
  otherwise (about 1,030 positions use the heading).
- Ruling 10. Lien-only headings ("First Lien") are `debt_unspecified` plus the lien. Cost: nothing today (all 851 also sit under a debt heading).
- Ruling 11. A new optional rule field `issuer_kind` (fund_vehicle): industry-level headings naming funds, vehicles or joint ventures state the
  issuer kind and no category; class-level joint venture sections keep `fund_interest`. Cost: a wider rule shape; a misjudged level changes
  about 250 positions.
- Ruling 12. "<lien> Secured Debt - <form>" without the word loan is `debt_unspecified`. Cost: none (rolls up to LOAN either way). The
  implementer applied it only to forms that do not say bond or note (accepted by the re-review).
- Ruling 13. "Loan instrument units" is loan, no type, still unsure. No cost stated.
- Ruling 14. The 20 positions with no category from any text are cash rows; their category comes from the cash flag. No cost stated.
- Ruling 15 (the reading rules of C4). Nearest class-stating heading per field; heading leads category and lien with parent and child
  refinement; cell leads type, heading type only where the cell is silent; issuer kind from any page source; cash category from the row flag;
  label a check only; `checked` only where two page sources state the same value. Cost: refined values rest on one source and are graded untested.
- Ruling 16. A guarded label fallback (`label_only`, untested) where no page source states a field and the label does not contradict the page's
  category. No cost stated in the ledger; measured: category 9, lien 2, type 85 published from the label (84 since ruling 49), 10 blocked and held.
- Ruling 18. A farther heading whose category conflicts with the nearest category heading is a superseded section: it gives no field and is listed
  as `superseded_section_heading`; the heading model is not changed. Cost: a true nested conflict is listed under the layout name.
- Ruling 19. No `label_differs` where the label equals an already held cell value. No cost stated.
- Ruling 21. No vocabulary change for LP or LLC interests under joint venture headings: one definitional finding for the owner. No cost stated.
- Ruling 22. The 60 positions published only after corrections are read without headings; a warn test at 0 for the case where headings would
  matter. No cost stated (measured: 0 of 60 would change).
- Ruling 27. K4 fails only on a non-zero principal. No cost stated.
- Ruling 31 (C9 design). Candidates are built as rows and applied only where a sign-off seed names the rule; the seed is empty; R1 split into four
  sub-rules. Cost: machinery exists before any rule is signed.
- Ruling 32. Every C9 rule has a separate sign-off key for candidates whose class rests on an unsure vocabulary line or the label fallback. No cost
  stated.
- Ruling 34. A class correction's basis is `default` where the read's value came from the default company, stated as reproduced by the default.
  No cost stated.
- Ruling 35. A correction on an unpublished position row is `no_op target_not_published`, not rejected. No cost stated.

Group B: rulings on rules and checks.

- Ruling 7. The production value-set drift test `cmp_class_prod_value_drift` warns, it does not fail: production changes independently of the
  branch. Cost: a new production value is seen as a warning only.
- Ruling 17. `int_text_class_position` renamed `int_class_position`; the by-name pytest exemption dropped. No cost stated.
- Ruling 20. The finding id includes the rule's mapped values. No cost stated (every class finding id changed once).
- Rulings 23 to 25 (C5). Text kinds compare letters-and-digits text; kind 1 only where the label states the field in both quarters, else
  `not_applicable` (counted); `prefix_only` rows flagged, kept in the model, left out of the owner list. No cost stated in the ledger (C5's
  record: an accented letter is dropped by the a-z, 0-9 form).
- Ruling 28. K2 unchanged; information-only K11 lists non-preferred equity with a rate. No cost stated.
- Ruling 29. K1 unchanged; information-only K12 lists debt with no tagged principal, split by what else is on the row. No cost stated.
- Rulings 37 to 41 (C11). Cause wording from production's code; the fund causes only on the four fields they explain; the lien cause requires
  production's loan category and is named `production_keyword_rule_finds_no_lien`; the above-ceiling test is an error; a keyword-precedence cause
  only if the word is found on at least 20 of 29 rows (it was found on 0, so not added). No cost stated.
- Ruling 42. The 29 rows of one issuer stay `not_yet_explained`, with the "mezzanine" lead recorded; no cause keyed on one issuer. Cost: 29 rows
  unexplained in the count, explained in the note. (Final review, minor M9: "mezzanine" is on production's own unsecured keyword list,
  `lien_classification.py:55-59`, so a cause keyed on that list, not on the issuer, would be a mechanism; the ruling stands, but its stated
  reason does not describe such a cause. Left for the controller.)
- Ruling 44. The seven ceiling tests (three above-ceiling: `baseline_cmp_class_above`, `baseline_int_correction_class_outcomes`,
  `baseline_int_class_position_issuer_kind_applied`; four coverage: `class_text_unmapped_fund_ceiling`, `class_text_dead_rule`,
  `class_text_screen_fund_ceiling`, `int_class_position_has_category`) stay errors. Cost: a legitimate new row stops a build until a person
  raises its ceiling. Partly replaced by ruling 48.
- Ruling 46 (final fix wave). `old_wrong` in `cmp_class` is renamed `page_sources_agree_production_differs` and means exactly that; the fund
  cause `equity_against_fund_issuer_kind` also takes the asset-category rows where production's word list on the instrument text gave FUND
  though its exposure stayed DIRECT. Cost if wrong: the new branch takes 2 rows today; a later row of the same shape with another
  real reason would be filed under the fund cause.
- Ruling 48 (final fix wave). The class step is upstream of the amounts layer; `baseline_int_correction_class_outcomes` and
  `int_class_read_basis_not_a_correction_target` become warnings with their ceilings unchanged; the other error tests of ruling 44 stay
  errors only if a failure cannot skip a model outside the class and comparison models (checked: none can; see "Structure to know").
  Cost if wrong: a new kind of class-correction outcome, or a correction aimed at one of the 32 positions the basis read differs on, shows
  as a warning that nobody is forced to read.
- Ruling 51 (after the final fix wave). The remaining error tests on `int_correction_class` and `int_class_read_basis` (keys, accepted
  values, no class field left deferred) stay errors although they are upstream of the amounts layer. Cost: a defect in the
  class-correction model stops the corrected amounts and names in a build until it is fixed.

Group A additions from the final fix wave (they change a published value, a recommendation or what the owner is told):
- Ruling 49. "Royalty Equity" (one fund) gets type `other`, so the label no longer fills it. Cost if wrong: 5 positions show type
  `other` where the instrument is in fact a warrant (the label of one of them says so); the line stays on the unsure list.
- Ruling 45. The records state first how little of the class is tested (the share on one printed source, the share checked, the count that
  disagree) and stop saying that only two funds lack an independent test. No cost stated (records only).
- Ruling 47. The controller's recommendations on R2a and R1d are corrected (R2a: do not sign until the 0.48 rows are examined or split out;
  R1d: do not sign yet, read two or three filings, with the reason restated). No cost stated (records only; nothing is signed).
- Ruling 50. The false note on the Blue Owl "LLC Interest" line is corrected and owner question 5 restated for every fund it touches. No cost
  stated (records only).

Process rulings (one line): no separate re-review of a fix round for C0, C1, C5, C8, C9, C10 and C11 (rulings 2, 6, 26, 30, 33, 36, 43; each
costs that a wording slip or a weak case survives to the final review); rulings 7 to 9 were sent to the C3 implementer mid-task.

### Implementers' rulings that change a value or a rule

Each is in its task report (`.superpowers/sdd/2026-11-29-text-slice-c-plan/task-N-report.md`) and the baseline.
- C2: `undecided` with an empty target rather than a fallback value (rows counted as their own cause in C11); `fund_interest` only with a
  fund-vehicle issuer; production's measured value set only, so `debt_security` rolls up to LOAN.
- C3: a text with only conditional rules counts as mapped and states nothing outside its condition; BCRED and HPS "Subordinated Notes" and BCRED
  "Units" give the type only, under a structured heading; headings that state a form ("revolving debt commitments") carry the type; trailing
  unbracketed digits read as marks; "Asset based lending and fund finance" states no issuer kind (140 positions keep the company default);
  "Vehicle Units" state the fund-vehicle issuer kind (31 positions).
- C4: a heading child with a cell parent is `refined` (the heading's child published); the cash flag comes before the label; a label with no
  category does not contradict the page; superseded sections are held rows with findings; a label lien the lien gate blocks is not held;
  positions whose instrument text a name correction changed are read from the corrected text (32 positions, 24 BCRED values change).
- C5: rows need a value on both sides; kinds 2 and 4 need a printed issuer and instrument; "the label states the class" means at least one
  position under the key in each quarter.
- C8: K2 is `not_applicable` for preferred equity; a tagged zero counts as present (K4 then changed by ruling 27); `; label_only` is appended to
  the reason, pass rows too.
- C9: R1c is defined without production (17 positions, not the 77 a production-defined list gives); R2's debt class is the family debt (loan,
  debt_security, debt_unspecified); the printed rate type is "a reference rate is printed on the row"; R2a and R3 set the cash leg to 0; R3
  covers every fund, not only the 893 Ares rows.
- C10: a withdrawal of an empty type where the roll-up holds empty is `already_absent`; a value outside production's set fails
  `value_not_known`; a correction that states a value stands over an issuer-kind effect.
- C11: production's row found through `cmp_row_set`; every differ and one-side-empty row gets a cause; the causes in a fixed order with
  `old_wrong` (now `page_sources_agree_production_differs`) last; three causes added on measured groups (43, 129, 66 rows) and one below 20 rows (16, allowed by ruling 38); the same cause on
  three fields; set-aside only for causes tied to a numbered C2 choice.
- C12: see "C12 rulings" in the baseline's final section (the fixture's invented rows, the sweep).

### Open for the owner, in order

1. The paid LLM run of task C7: DONE 2026-11-30 (owner's go the same day; 1.80 USD of the 5 USD ceiling). The short list it produced was
   ANSWERED by the owner on 2026-11-30 and built: rulings 53 to 56 under "Owner rulings of 2026-11-30" at the end of this section.
2. The C9 sign-off page `c9_owner_sign_off.md`. Nothing is signed; nothing is applied. The controller's recommendations, one line each:
   R1a sign (the principal is the share count); R1b do not sign yet (decide R3a first); R1c read the 17 lines, then sign; R1d do not sign yet
   (for the fund with most rows both printed sources say equity and the principal is within 1.5 pct of cost on 60 of 73, so an amount invested
   is the likelier reading, but that is a reading of numbers: a person should read two or three filings first); R1d_unsure_basis no controller
   recommendation (implementer: do not sign); R2a do not sign until the 15 rows at 0.48 are examined or split out (no existing column marks
   them, so no split key was built); R2a's unsure-basis rows do not sign yet; R2b sign with R2a (no R2b value is below 1); R3a the owner's
   question, no recommendation to sign today (it changes what the all-in rate means on 834 preferred positions); R3b do not sign (wait for
   R3a); R4 do not sign (production keeps 245 of 259 principals). (Corrected in the final fix wave, ruling 47: R2a said "sign without its
   unsure-basis rows" and R1d said the class "comes from a heading alone", which holds for 11 HPS positions only.)
3. The 16 choices of `c2_value_lists.md` (the lists and the roll-up). Not yet read.
4. The vocabulary sheet `c3_class_vocabulary.csv` with `c3_class_vocabulary.md`: the first 100 lines, every line that differs from production,
   and the 22 unsure lines (20 until C12 added the two Apollo brand headings that name a "Fund"; 21 since ruling 54 of 2026-11-30). Not yet read.
5. CLOSED 2026-11-30 by owner ruling 56 (below): an ownership interest in a joint venture or fund vehicle is `fund_interest` in every fund;
   by owner ruling 57 (same day) the 24 Ares subordinated certificates and notes of a fund vehicle are `fund_interest` too; a loan to a fund
   vehicle would keep its category (the controller's boundary; none exists today). The question
   as it stood before the ruling: Should a joint-venture (or fund-vehicle) interest have ONE category across the funds, and which? The same kind of position rolled up
   differently by how the page prints it (`q_cf_7_jv_by_fund.sql`; positions over all quarters, latest-quarter positions and fair value):
   - Printed as a SECTION of the schedule ("Investments in Joint Ventures"): category `fund_interest`, rolls up to production's FUND. BCRED 31
     positions (latest 2, 1,660.3M), HPS 11 (latest 1, 415.4M).
   - Named at the industry level ("Joint ventures", "Investment Funds and Vehicles") or only in the cell ("Vehicle Units"): the cell's equity
     category with issuer kind fund vehicle, rolls up to EQUITY_COMMON (or EQUITY_PREFERRED) with exposure FUND. Blue Owl "Joint ventures" 27
     (latest 3, 399.1M) and "Investment funds & vehicles" 1; Ares "Investment Funds and Vehicles" equity 204 (equity_unspecified 163, preferred
     24, common 17; latest 13, 44.2M) and debt claims 24 (the subordinated certificates, LOAN with exposure FUND; latest 1, 1,152.8M); BCRED
     "Vehicle Units" and "Additional Vehicle Units" 31 (latest 2, 3.7M).
   Within BCRED and HPS the same question shows as held differences: 24 positions where a joint-venture heading and an equity cell differ
   (BCRED 18, HPS 6) and 31 whose superseded heading pairs fund interest with equity (BCRED 29, HPS 2) (`q_c12_m2_jv_interest.sql`; the
   pointer of 2026-11-29 said 22 and 126, which did not reproduce). Asked 2026-11-29, not answered. (Restated in the final fix wave, ruling
   50: it was asked for BCRED and HPS only.)
6. The vocabulary leads of C11 (`c11_vocabulary_leads.csv`, 3 lines: a printed cell text whose line gives a value production does not hold).
7. The freshness list `c5_class_freshness.csv` (499 rows; 498 before ruling 49: the page and the label drifting apart between quarters; which side is stale is not
   known).
8. From C10: should the label fallback give a type the page does not state? (The one applied class correction withdraws such a type.)
9. Vocabulary or definition questions from the final review (each follows the stated rules; each is questionable):
   (a) The roll-up row that sends `structured_unspecified` to asset category LOAN was written to match production; 5 HPS asset-category
   corrections to LOAN on CLO rows count as reproduced only through it (`q_cf_8_minor_counts.sql`): consistency by construction.
   (b) A warrant read differently in two quarters: HPS "ONE Group" is `equity_unspecified` (heading "Equity Investments", type warrant from the
   label) in 2024-09-30 and `warrant` (cell "Warrants") in 2026-03-31, because the label fills an empty field but never refines a category the
   page states (the review's hand-worked positions 23 and 31; not re-measured here).
   (c) BCRED "Blocker Note" under "Equity and other": published category `equity_unspecified` (the heading leads) with type `bond_or_note` (the
   cell leads type): 14 positions published as "equity, bond or note".
   (d) The joint-venture interest of item 5. CLOSED 2026-11-30 (ruling 56).
   (e) Ares "Subordinated notes" of one CLO (7 positions, 2022-09-30 to 2024-03-31) read as `debt_security`, subordinated, fund-vehicle issuer
   (LOAN), while BCRED's "Subordinated Notes" under a structured heading are `structured_equity`; K5 flags 6 of the 7 (counted in shares, no
   principal; the review's counts, not re-measured here). The review asked to put this line on the unsure list; not done in the fix wave, because the flag would move cmp_class rows
   (cause `class_from_unsure_rule`) and C9 candidates (to `_unsure_basis` keys), and ruling 49 allowed one vocabulary change only.
10. Nothing is pushed.

### Not done

- Task C6 (totals) is out of the slice by the owner's decision. Task C7 was run on 2026-11-30; the reader is not adopted as a standing flag
  (no `int_text_class_reader`, no seed).
- Limits each task recorded (detail in the baseline): C0's member reading table was fitted to the sums; C3 maps no dated rule, and a class in
  heading words outside the screen list is not seen; C4's 60 positions published only after corrections are read without headings, and their
  held values are not findings; C5 is keyed on text, not position, and cannot say which side is stale; C8's K1 passes a debt position with only a
  spread or only a rate, and K2 does not see a fixed rate on common equity (K11 lists it); C9's 40 PIK-only rows are reached by no rule, and
  the C9 candidates read `int_class_position` (the read plus the issuer-kind correction), so an applied asset_category or type correction (none
  today on a candidate) would not reach them; C10's 6 corrections on joint venture schedule rows are judged against no read, and the issuer-kind and
  undecided paths are exercised on invented rows only; C11's fund causes read production's exposure as the trace of its word list (which word
  fired is not checked) and 99 rows stay `not_yet_explained`.
- Two page-model defects found, not fixed (for slice P): a heading row that carries tagged facts is not taken as a heading (Blue Owl, one
  filing, 135 revolvers read under the earlier "delayed draw" commitments heading); an earlier section heading is kept above the one that replaced
  it (BCRED 272 positions, HPS 124).
  - Heading row with facts: fixed by totals T4 (its facts are nil, on an unresolved context; 5 rows admitted; Blue Owl cell_differs_from_heading 135 -> 0).
  - Superseded section heading: fixed by totals T4 for sections a labelled total closes (superseded_section_heading held rows 451 -> 110: BCRED
    327 -> 16, HPS 124 -> 94; the rest have no matching total). Baseline totals, section T4.
- Found, not fixed, for the rates layer (slice 4 normalisation): 15 Blue Owl positions of R2a ("Unsecured notes", 2023-03-31 to 2026-09-30)
  carry a PIK rate of 0.48 after the upstream `fraction_to_percent` step, which looks unscaled; production holds the same value; not examined.
- Not exercised in the CI fixture (unit tests only): a conditional rule that fires (the fixture prints no structured heading); a label blocked
  because it contradicts the page (`label_contradicts_page`; it needs a vocabulary line that is wrong on purpose). `cmp_class` is not built in
  CI (it reads `fact_observation`); its unit test runs. Freshness has 0 rows in the fixture (one quarter per fund). The final review adds:
  the baseline ceiling tests (excluded from the fixture by path), a signed C9 rule (unit test only), an applied issuer-kind correction
  (invented rows in a unit test only), and `int_class_read_basis` differing from the read of record.
- The stale table `int_text_class_position` is still in the local `target/warehouse.duckdb` (README, section "Class", says how to drop it).
- No change to production, `pipeline/`, `data/` or `AGENTS.md`.

### Next

Slice I (industry: what an industry heading means). Then the totals slice, to be planned with the owner (`2026-11-29-totals-slice-discussion.md`).
Then F (footnotes).

### C7, the run (2026-11-30), and the order of work after slice C

Owner, 2026-11-30: go on the paid run; push slice C and open the pull request into `dev` once C7 is in; the totals slice comes BEFORE
slice I (industry), then F.

The run: `warehouse/text_runs/2026-11-30_class_run1/` (`evaluation.txt`, `class_reader_rows.tsv`, `proposals/`, `usage.csv`). 459 texts,
each read twice by `claude-sonnet-5-5` with the option lists forward and reversed: 918 requests, 913 valid replies, 5 invalid (malformed
JSON, one order each), 1.80 USD. The system prompt is cached (prompt caching); without that the dry run estimated 6.47 USD.

| Field | Repeat agreement (fwd = rev) | Agrees with the vocabulary | Confident and different |
|---|---|---|---|
| category | 448 of 454 | 410 of 448 (92 pct) | 17 |
| lien | 453 of 454 | 452 of 453 | 0 |
| instrument type | 450 of 454 | 442 of 450 (98 pct) | 0 |
| issuer kind | 454 of 454 | 445 of 454 (98 pct) | 0 |

What it shows, read line by line by the controller (no person read a page):
- The 17 confident differences are NOT conflicts. All are cells of one fund's structured-finance section that print only a class letter
  ("Class E") or "Subordinated Notes": the vocabulary gives the cell no category because the heading gives it, and the reader, which was
  shown the heading path, answered from the path. The published value is the same. The same holds for most of the 38 category differences.
- No difference is a mapping error by the rules of this slice. The differences that are real questions, all at medium or low confidence:
  (1) "First Lien Secured Debt - Revolver" (one fund, 1,433 positions): the vocabulary says `debt_unspecified` because the words do not
  say loan (ruling 12); the reader says `loan`. (2) "... Mortgage Loan (DD)" (5 positions): the reader takes delayed draw; the vocabulary
  takes no type (already on the unsure list). (3) "Vehicle Units", "Additional Vehicle Units" (31 positions): the vocabulary sets issuer
  kind fund vehicle (ruling 11); the reader says the words do not state it, at low confidence. (4) Headings "Investment Funds and
  Vehicles", "Joint ventures", and cells "Investment partnership", "Limited partnership interest": the reader reads the category
  `fund_interest`; the vocabulary sets issuer kind only. This is open owner question 5 seen again, not new. (5) Headings "First Lien",
  "Second Lien": the vocabulary infers `debt_unspecified` from a lien; the reader says no category is stated.
- By the adoption rule written before the run (not adopted on agreement alone; adopted only if its disagreements include real mapping
  errors): the reader is NOT adopted. Nothing reads its output. The run folder stays as evidence.

What it does not show. Agreement of two models on the same printed words is not correctness, and the second model may share the first's
reading habits. It reads the mapping lines; it does not test whether a position sits under the heading the page model gives it. It does
not change the fact that almost every published class rests on one printed source: the totals slice is still the only independent check.
Controller's change to the built sender, with cost if wrong: prompt caching on the system block and a reply limit of 2,000 tokens
(the first build's 600 risked cut-off replies). If wrong, cost only; the cost stop bounded it at 4.50 USD.

Status of the five items above after the owner rulings of 2026-11-30 (next subsection): (1) answered, ruling 53; (2) answered, ruling 54;
(3) answered, ruling 55; (4) answered, rulings 56 and 57 (equity and debt securities of a fund vehicle are fund_interest); (5) the "First Lien" / "Second Lien" headings were not asked and stay as ruling 10 has them.

### Owner rulings of 2026-11-30 (rulings 53 to 57), and how each was built

OWNER decisions, 2026-11-30, in session; built on base `21c615b6`. Counts: baseline section "Owner rulings of 2026-11-30", each with its
query (`scripts/text/q_co_*.sql`; old -> new against a copy of the base build). Agreement is consistency, not correctness; no page was read
by a person.

- Ruling 53 (A). Owner: "Economically I believe revolvers are loans." Replaces ruling 12 for these forms. Six vocabulary lines move from
  `debt_unspecified` to `loan`: Apollo cell "First Lien Secured Debt - Revolver" (1,433 positions), the two Blue Owl headings "...
  revolving debt commitments" (130), and, as the CONTROLLER's extension of the owner's sentence to delayed draws, Apollo "First Lien
  Secured Debt - Delayed Draw" (1,295) and the two Blue Owl headings "... delayed draw debt commitments" (332). Cost if the extension is
  wrong: those 1,627 lines' positions (Apollo 1,295, Blue Owl 332 heading positions) go back to `debt_unspecified`; no roll-up value
  moves either way (both roll up to LOAN). The delayed-draw extension was the controller's; the owner CONFIRMED it on
  2026-11-30 after the question was explained ("nothing changes"): a delayed draw facility is a loan. Notes in the vocabulary file that
  call it the controller's extension predate that answer. "Delayed Draw Note" stays `debt_security`; plain "First Lien Secured Debt" stays
  `debt_unspecified`. Published effect: Apollo 2,728 positions change category (revolver 1,433, delayed draw 1,295; latest quarter 328
  positions, 1,948.5M); Blue Owl 462 positions under the commitment headings keep category loan but go from `refined` to `agree`
  (grade checked: the heading now states loan as the cell does). No cmp_class row moves.
- Ruling 54 (B). Owner: "(DD)" means delayed draw. Apollo "First Lien Secured Debt - Mortgage Loan (DD)": type `delayed_draw`, off the
  unsure list (22 -> 21 lines). 5 positions (latest 1, 36.5M); production instrument type Delayed Draw Term Loan, where production holds
  none (cmp_class `production_type_empty` 19 -> 23 over all funds).
- Ruling 55 (C). Owner, asked whether "Vehicle Units" names a fund vehicle: "I believe so" (his words; not "certain"). No mapping change:
  BCRED "Vehicle Units" and "Additional Vehicle Units" keep issuer kind fund_vehicle (ruling 11); their notes record the answer. Under
  ruling 56 their 31 positions (latest 2, 3.8M) become `fund_interest`.
- Ruling 56 (D). Owner: "economically JVs and fund interests are the same, i.e. there is part ownership of the underlying assets of the
  entity. There may be some control differences however." Closes open question 5 and the inconsistency ruling 50 described. Built as ONE
  general step in the read (macro `class_text_read`), not as vocabulary data: vocabulary cannot express it, because an industry heading
  that stated `fund_interest` would also turn the debt cells under it into fund interests. Where a page source (cell or non-superseded
  heading; not the label, not a correction) states the issuer kind fund_vehicle and the category is equity_unspecified, common_equity or
  preferred_equity (new seed column `class_category.fund_vehicle_category`), the category published is `fund_interest`. Moved: 263
  positions (Ares 204, BCRED 31, Blue Owl 28; latest quarter 18 positions, 447.1M), all from production asset category EQUITY_COMMON or
  EQUITY_PREFERRED to FUND; exposure, asset class and index classification unchanged (FUND; undecided; undecided). Issuer kind stays
  fund_vehicle on all of them. The "control differences" are NOT modelled: a joint venture is not told apart from a passive fund interest;
  the printed heading text stays on the row. As built on 2026-11-30 before ruling 57, debt claims on fund vehicles kept their debt category
  and lien (Ares only, 24 positions, "Subordinated certificates" 17, latest quarter 1 position, 1,152.8M, and "Subordinated notes" 7, none
  in the latest quarter). CORRECTED by ruling 57 below: those 24 are now `fund_interest`.
- Ruling 57. Owner, 2026-11-30, on the 24 Ares positions above: "fund interest, for consistency. look-through data on JVs and fund
  interests, where disclosed, is a point for another time - at that point fund interests can be tagged debt, equity, or something else
  entirely based on underlying." Replaces the "a debt claim keeps its debt category" part of ruling 56 for them; plan question 7 now holds
  only for loans. Built as narrowly as the data allows: the seed column `class_category.fund_vehicle_category` is set on `debt_security`
  only (the same step as ruling 56); NOT on `loan` or `debt_unspecified`. That boundary is the CONTROLLER's: a loan to a fund (fund
  finance, a subscription or NAV facility) is a real loan, not part ownership; no such position exists today. Cost if the boundary is
  wrong the other way: a future senior note of an unrelated fund printed under a fund heading would be published as fund_interest. The
  printed lien "subordinated" is not published (fund_interest takes no lien) and is HELD as `lien_without_debt` (24 held rows, 2
  findings), not lost; the type stays as printed (certificate 17, bond_or_note 7); `fund_vehicle_step_from` = debt_security, grade
  untested. Roll-up LOAN / PRIVATE_CREDIT / FUND / PRIVATE_CREDIT_FUND -> FUND / undecided / FUND / undecided. Production holds LOAN,
  Unsecured (certificates) or no lien (notes), DIRECT exposure, DIRECT_LENDING (certificates) or STRUCTURED_CREDIT (notes); the latest
  certificate (2026-09-30) is in a quarter production does not hold. Consequences, listed and not suppressed: K7 (fund interest carries
  no debt terms) fails on the 17 certificates (rate and spread); K1 and K5 no longer test them (K1 Ares 448 -> 442, K5 19 -> 13); 18
  positions ENTER C9 rule R1 (R1d 17, R1c 1), including the 1,152.8M certificate; nothing is applied, and the C9 page now says no R1 list
  may be signed without excluding or deciding them; cmp_class: lien_position 16 rows go from `rollup_drops_lien_for_fund_vehicle` to
  `not_yet_explained` (production Unsecured, this layer no lien; no cause of the closed list describes a lien held because the category
  takes none: a NEW unexplained group, listed in `c11_not_yet_explained.csv`, not given a cause), asset_category `production_follows_label`
  Ares 56 -> 79, asset_class and index_classification `fund_vehicle_from_page` 7 and 23 -> `rollup_undecided`.
  Results after ruling 57: full build `PASS=1670 WARN=138 ERROR=0 TOTAL=1808`; pytests 465 passed; CI fixture `PASS=1215 WARN=6 ERROR=0
  TOTAL=1221`, finding ids identical. Account: baseline subsection "Ruling 57".
- Deferred by the owner (2026-11-30): look-through of joint ventures and fund interests (tagging a fund interest by its underlying
  holdings, where disclosed) is a point for another time.

Implementer's rulings within these, with the cost if wrong:
- 56a. The step's grade is `untested` even where cell and heading agree on equity (57 positions: BCRED 31, Blue Owl 26 lose `checked`):
  no page source states fund_interest itself. Cost: 57 fewer checked categories than a literal reading of ruling 15 gives.
- 56b. Status, source and rule of a stepped category stay those of the reading that gave the ownership category; the replaced category
  is kept in a new column (`fund_vehicle_step_from`, `category_fund_vehicle_step_from`). Cost: a reader of `category_rule_id` sees an
  equity line behind a fund_interest value unless he reads that column.
- 56c. Held values are not changed: the 24 positions where a joint-venture section heading and an equity cell differ (BCRED 18, HPS 6) stay
  held as `cell_differs_from_heading`; the published value there was already fund_interest. Cost: 24 held rows the owner now deems the same
  economically stay on the list.
- 56d. Warrants are not in the step (a right to buy, not part ownership); none sits on a fund vehicle today. The label's issuer kind does not
  fire the step; none does today either. A category that came from the label (7 Ares positions, `label_only`) on a page-stated fund vehicle
  does fire it.

Counts that moved (old -> new): category checked 955 -> 1,360 (Blue Owl +462 -26, BCRED -31); category agree 955 -> 1,417; K4 failures
202 -> 193 (Blue Owl 9 joint-venture interests with a principal are fund_interest now; K7 passes on them); class constraint findings 50 ->
54 (the 462 Blue Owl K1 positions regroup under the heading rules, not new failures); freshness rows 635 -> 629 (Apollo); held rows and
findings unchanged (765, 74); C9: no position entered or left a sign-off key (4,329 candidate rows); cmp_class: asset_category
`fund_vehicle_equity_keeps_equity_category` 129 -> 0, now equal; `production_follows_label` 6 -> 101 and `class_from_label_only` 0 -> 7
(production holds EQUITY_COMMON or EQUITY_PREFERRED from the label's words where this layer now says FUND); `equity_against_fund_issuer_kind`,
`rollup_undecided` and `not_yet_explained` unchanged. No new unexplained group.

Results of rulings 53 to 56 (2026-11-30; ruling 57's results are in the baseline's section "Ruling 57"): full build `PASS=1670 WARN=138 ERROR=0 TOTAL=1808` (one new test, `class_category_fund_vehicle_category_valid`);
`warehouse/pytests` 465 passed; CI fixture `PASS=1215 WARN=6 ERROR=0 TOTAL=1221`, unit 121, second build 74, finding ids identical (no
fixture expectation changed). Ceilings set to the measured values: `cmp_class_max` (four lines), K4 Blue Owl 128 -> 119, freshness Apollo
11 -> 7 and 23 -> 21, type no_value Apollo 973 -> 968. Nothing is pushed by the implementer.

## State after the totals slice, 2026-12-01 - READ THIS FOR THE TOTALS WORK

Branch `warehouse-totals`, off `dev` at `e42cdc59` (owner, 2026-11-30: "create a new branch off dev"). Plan
`2026-11-30-totals-slice-plan.md` (commits `8952c132`, `2e9da4d1`) with its owner answers of 2026-11-30. The slice ran from
`735052ea` (task T0) to the task T12 commits. Nothing is pushed: every commit is local. Account of every task, with counts,
the query behind each count and "what this cannot show": `baseline_totals_2026-11-30.md`; its last section "Final counts of
the totals slice" re-measures the counts below (queries `scripts/totals/q_t12_*.sql`). Controller ledger:
`.superpowers/sdd/2026-11-30-totals-slice-plan/progress.md` (rulings 1 to 22). Results at T12 (2026-12-01): full build
(`--threads 2`) `PASS=1870 WARN=152 ERROR=0 TOTAL=2022`; `warehouse/pytests` 565 passed; CI fixture build `PASS=1396 WARN=6 ERROR=0 TOTAL=1402`, unit step `PASS=139`, second
build `PASS=110`, finding ids identical across two builds (2, 2, 2, 4, 3). Start of the slice (`dev` at `e42cdc59`, the last
lines of slice C, after ruling 57): `PASS=1670 WARN=138 ERROR=0 TOTAL=1808`, 465 pytests, fixture `PASS=1215 WARN=6
ERROR=0 TOTAL=1221`. WARN rose by 14 over the slice: each new warning is a count test sitting at its measured ceiling
(listed in the baseline's final section). Final fix wave (2026-12-01, rulings 23 to 26): full build `PASS=1876
WARN=146 ERROR=0 TOTAL=2022` (the six per-fund block tests now warn only above their ceiling); pytests 566 passed; CI
fixture `PASS=1396 WARN=6 ERROR=0 TOTAL=1402`, unit step `PASS=139`, second build `PASS=110`, ids identical. Baseline, last
section.

**What this slice does not show.** A block that ties shows only that the printed rows add up to the printed total. It does
not show that any row is right, that a row sits under the right heading, or that a heading means what it says: a
consistent page with a wrong row in a block that still ties (two errors that offset, a row under the wrong industry inside
a block that ties, a right value with a wrong meaning) passes. The check cannot see blocks with no membership (1,578, most
of Apollo's 2023 to 2025 blocks and HPS's older ones), a member worth 0, which side of a miss is wrong, or a total that
is not tagged. The 99.2 pct holdout tie rate (8,094 of 8,162) is unseen evidence for the 27 per-fund layout rules only.
T4's general membership and section-closing steps were revised while holdout page layouts were in view (BCRED 2022-09-30,
HPS 2025-03-31 and 2023, Blue Owl 2025-03-31, Apollo 2023 and 2025-09-30), so for blocks a general step decides the holdout
rate is not unseen evidence. By recorded membership source (`scripts/totals/q_tf_5_holdout_split.sql`): blocks decided by
a layout rule tie 7,177 of 7,223 (99.36 pct), blocks decided by a general step 917 of 939 (97.66 pct); a rule-decided
block can still lean on T4's section closing. 42 pct of Apollo's and 79 pct of HPS's holdout blocks were not described at
all. (Said before 2026-12-01: "The 99.2 pct holdout tie rate is for blocks a rule could describe".) The agent's causes are leads from a model, not verdicts: its accuracy was
measured only on errors we planted. No page was read by a person beyond the rows listed under "Eye check" in the
baseline (task T0); every later row was read as query output. A passing CI fixture shows the rules run as stated on
invented rows, nothing about the five funds' data.

### What is built

Account of each task: `baseline_totals_2026-11-30.md`, one section per task. What differs per fund is a `block_layout`
rule row in the wrapper copies (loader version 15), written from `scripts/totals/layout_rules.json`. No model holds a CIK
or a fund name. A layout rule decides which rows belong to a block; nothing changes an amount, nothing is corrected from a
total, and no difference is plugged. Models by task with their grain: README, section "Totals", table "Models by task".

| Task | What | Models (grain) |
|---|---|---|
| T0 | Measurements moved into the repository; the holdout fixed (2 fitted filings per fund, 3 seen, 64 holdout) | none (queries `q_t0_*`, `holdout_2026-11-30.csv`) |
| T1 | Role edit: a context with no investment identifier whose only axes are class, industry, affiliation or issuer (or none) and that carries the fair value at the period end is `aggregate` by rule 10 | `int_role_structure`, `int_source_row` (per context); seed `aggregate_axis` (per axis) |
| T2 | One narrow table describing every aggregate: how recognised, level, kinds and members, fair value, twin, block key | `int_aggregate` (per aggregate context) |
| T3 | Printed total rows placed on the page, with findings for totals on unresolved or non-aggregate contexts | `int_page_total_row` (per printed total row), `int_page_total_row_finding` (per finding) |
| T4 | Total rows close sections in the heading model; a heading row may carry facts; a page-top repeat after a closing total is new | `int_page_heading_total`, `int_page_heading_close` (per total row); `int_page_heading`, `int_position_heading` changed |
| T5 | Block membership: general steps plus 27 per-filer layout rules; one acceptance run on the holdout | `int_block_layout_rule` (per rule), `int_block_open` (per block), `int_block_member` (per block and member), `int_block` (per block) |
| T6 | Block sums, statuses, hints and findings, tolerance 0 printing units, printed basis | `stg_totals_holdout` (per filing), `int_block_check` (per block), `int_block_finding` (per finding) |
| T7 | Proof by seeded errors: 21 cases, 41 expected rows; one code path (macro `block_check`); proof of the check's sums and hints only (a seeded error edits one block's membership or one value; nothing upstream sees it) | `stg_totals_seeded_error`, `stg_totals_seeded_error_expected`, `int_block_seeded_trial` (per case and block) |
| T8 | The warehouse ledger: stable finding ids, an append-only decisions store with hashes, states, carry-forward | `ledger_finding`, `ledger_state` (per finding), `stg_ledger_decision`, `ledger_orphan_decision` (per decision); `ledger/record_decision.py` |
| T9 | The block agent: bundles, the paid run on seeded then real findings, the evaluation; proposals NOT recorded | none (scripts; run folder `text_runs/2026-11-30_block_run1/`) |
| T10 | Reconciliation numbers per fund and date; macro fix of ruling 22 | new columns in `fact_fund_period` (per fund and date) |
| T11 | Production's fair values on the same blocks, comparison side only | `cmp_block` (per determined block) |
| T12 | Parked fixes, the test sweep, the records | tests, scripts, docs |

### Owner decisions and how each was built

| Date | Decision | How it is built |
|---|---|---|
| 2026-11-29 | Totals are their own slice (taken out of slice C as task C6) | This slice |
| 2026-11-29 | Extend the row role; do not add ever more columns | T1 edits rule 1 into rule 10; the detail is in one narrow table (T2) |
| 2026-11-29 | Split aggregates into totals and subtotals | `int_aggregate.level` (total, subtotal, cross_subtotal, unknown); T6 compares positions with each block |
| 2026-11-29 | Membership from the page and iXBRL, not from a mapping of class values | T3 places totals on printed rows; T5 opens blocks at printed headings and rows |
| 2026-11-30 | Edit the existing role logic, not a second classifier | T1: one role value `aggregate`, rule 10 inside `int_role_structure` |
| 2026-11-30 | Total rows close sections in the heading model, as its own task, effect measured | T4: 0 published name or class values moved; 475 published positions' heading path moved (Ares 9, BCRED 264, Blue Owl 136, Apollo 20, HPS 46; baseline T4 fix round 1, against the 5b6056eb snapshot) |
| 2026-11-30 | Per-filer layout rules in the wrapper, accepted only on filings they were not written from | T5: 27 rules from fitted filings only, one acceptance run on the holdout; holdout determined blocks tie 8,094 of 8,162 (99.2 pct), unseen evidence for the 27 rules only: T4's general steps were revised with holdout layouts in view (layout rule 7,177 of 7,223, general step 917 of 939; `q_tf_5_holdout_split.sql`) |
| 2026-11-30 | Zero tolerance; every block that does not tie is a finding; all go to the ledger | T6 tolerance 0 units; T8 lists all 79 block findings |
| 2026-11-30 | A warehouse ledger that will replace production's when the warehouse replaces production | T8, `warehouse/ledger/`; production's ledger still drives sign-off |
| 2026-11-30 | Note-table class totals (old part C) left out | Not built |
| 2026-11-30 | No write path to production | T11 reads production only through `cmp_row_set`; nothing writes |
| 2026-11-30, answer 1 | A block with no membership: one finding per fund and layout | `layout_not_described`, 10 findings over 1,578 blocks |
| 2026-11-30, answer 2 | A re-filed quarter keeps its finding id; the decision reopens only if the numbers changed | Block id from fund, date, schedule identity and block key (ruling 19); `seen` carries the numbers (T8) |
| 2026-11-30, answer 3 | T9: Sonnet, seeded errors first, the paid run waits for the go | Run with `claude-sonnet-5-5`, seeded set first |
| 2026-11-30 17:40 | "keep going, with a 20$ T9 ceiling but aiming for 10$" | Hard stop 20 USD; spent 4.04 USD |
| 2026-11-30, answer 4 | T11 kept, last, read-only | `cmp_block` |
| 2026-11-30, answer 5 | T4 moves accepted only listed and explained; stop above about 600 | 0 published moves |

No owner decision dated 2026-12-01 is in the ledger or the plan; the work of 2026-12-01 (the paid run, T10, T11, T12) ran
on the decisions above.

### Counts (full tables and their queries in the baseline, section "Final counts of the totals slice")

| Count | Value |
|---|---|
| Rule 10 contexts (tagged totals made aggregate) | 13,954 (Ares 6,360, BCRED 1,769, Blue Owl 964, Apollo 3,056, HPS 1,805); 0 published rows changed (T1) |
| Aggregates | 15,720 (total 77, subtotal 9,905, cross_subtotal 5,691, unknown 47); twins 26 |
| Printed total rows | 14,393: aggregate 12,579, entity_schedule_total 1,601, context_unresolved 157, context_not_aggregate 48, not_period_end 8 |
| Heading defects (T4) | superseded_section_heading 451 -> 110; Blue Owl cell_differs_from_heading 135 -> 0; HPS page-top continuations 13 -> 10; 0 published name or class values moved; 475 published positions' heading path moved (Ares 9, BCRED 264, Blue Owl 136, Apollo 20, HPS 46) |
| Layout rules | 27 (Ares 2, BCRED 8, Blue Owl 10, Apollo 2, HPS 5) |
| Blocks | 12,569: ties 10,872, not tied 69, line item 50, no membership 1,578 |
| Acceptance (determined blocks that tie) | fitted 2,006 of 2,006; seen 772 of 773; holdout 8,094 of 8,162 (99.2 pct; 1,578 holdout blocks with no membership); the holdout is unseen evidence for the layout rules only (ruling 23) |
| Hints on the 69 misses | rounding_1_2_units 52, neighbour_offsets 41, equals_row_in_block 10, equals_one_member 6, equals_adjacent_row 1, none 6 |
| Findings in the ledger | 489, all open (block 79, total row 205, text rate 62, text class 58, class constraint 53, text name 31, name corrected 1); 0 decisions; the 205 total-row finding ids all changed on 2026-12-01 (schedule identity in place of the table ordinal; count unchanged) |
| Seeded trial | 21 cases, 41 of 41 rows as expected |
| Paid agent run | 4.04 USD; seeded cause right 31 of 40, row named 36 of 40, repeat 40 of 40; real: 64 agree (rounding 48, layout 15, cannot_tell 1); 6 seeded bundles hid the seeded row's cells: the 2 with a large change (t7-11) were read right, the 4 misses are the 4 compacted bundles of the two small changes (`q_tf_7_seeded_compact.sql`; said before 2026-12-01: "the 4 seeded misses are the 4 bundles that hid the seeded row's cells"); 19 of the 64 agreeing real proposals sit on compacted bundles, 10 of them rounding (unconfirmed); 40 bundles come from 20 cases (13 of 20 right on every bundle); repeat = fwd against rev, not a resample |
| T10 | 80 fund-dates; fund-total agreement 59 agree, 5 disagree; published row sum ties the filed total at every date with a filed total (said before 2026-12-01, cut off: "at every date with one") |
| T11 | both tie 10,066; both miss 69; production-only miss 17 (all BCRED cash convention, 5,066M absolute); our-only 0; not comparable 789 |

### Controller rulings, with the cost if wrong

The ledger is `.superpowers/sdd/2026-11-30-totals-slice-plan/progress.md`, rulings 1 to 22. The cost is as the ledger states
it; where it gives none, that is said.

Group A: rulings that change what is published, found or counted as a finding.

- Ruling 2. The three 2026-03-31 filings the measuring run read (Ares, Blue Owl, Apollo) are `seen`, not holdout; the
  acceptance table reports fitted, seen and holdout apart. Cost: 3 filings less unseen evidence.
- Ruling 8. The 8 Ares positions added by `add_row` corrections on issuer-axis contexts were checked for a double count in
  T2: none equals its issuer's other positions summed (nearest 14.4M away), so no owner finding. Cost: if one is an issuer
  subtotal after all, a double count in the published rows (not shown by a sum).
- Ruling 11. A printed row whose context is a position or a comparative is not a total-row candidate. Cost: a total tagged
  on a position context is missed (0 labelled measured; an unlabelled one cannot be told from a position row).
- Ruling 12. Four statuses besides aggregate: context_unresolved (findings), entity_schedule_total (a count), not_period_end
  (a count), context_not_aggregate (findings). Cost: JV schedule totals stay unchecked (already so by ruling 7).
- Ruling 13. Rows of all positions, published or not, are not total rows. No cost stated.
- Ruling 14. entity_schedule_total needs the entity axis AND a schedule holding no published position. Cost: 40 more
  findings (all from the BCRED row c-6276, owner item 2).
- Ruling 16. No dated rule version now; an undescribed layout is one finding per fund and layout; the 68 holdout misses are
  block findings and T9 material. Cost: older HPS and Apollo blocks stay unchecked until a rule version is written.
- Ruling 17. A fund rule that finds no member falls back to the general step; decided AFTER the holdout run, so both
  versions of the acceptance table are reported. Cost: a general step that ties by coincidence where the filer's layout
  differs (4 BCRED holdout blocks moved from no membership to tied).
- Ruling 19. The block finding id holds the schedule identity (fund, or a JV's entity member; the ordinal only as a
  fallback), the label key only where needed. Cost: a reworded label still orphans a decision (38 blocks carry the label
  key); all 69 block finding ids changed once.
- Ruling 21. A text finding's `seen` keeps its position count. Cost: about 205 text findings reopen when their group gains
  a position (owner item 5).
- Ruling 22. The implementer's fix of macro `filed_total_excludes_cash_declared` is accepted: since `e1df3d6f` (D16) it
  treated every fund as declaring the ex-cash basis. No tie changed; the basis label of Ares, Blue Owl, HPS and 3 Apollo
  dates becomes with_cash. Cost if wrong: none on ties (owner item 7).

Group B: rulings on rules and checks.

- Ruling 1. The block key is (cik, report date, schedule, level, member or label key), not the accession. Cost: a re-key
  in T8 (it was re-keyed once more by ruling 19).
- Ruling 3. The role cross-check does not apply to rule 10; term facts on those contexts are kept as attributes of the
  aggregate. Cost: low, nothing on these contexts is published.
- Ruling 4. Two fair-value facts at different precision on one context stay aggregate; T2 takes the finer (45 Ares
  contexts). Cost: low.
- Ruling 5. Rule number 10 for the new branch; the descriptive role columns of `cmp_row_set` change on the 8 Ares add_row
  rows. Cost: none on values.
- Ruling 6. The ambiguous axes stay excluded (FinancialInstrumentAxis, DebtInstrumentAxis, LongtermDebtTypeAxis,
  StatementEquityComponentsAxis). Cost: some Apollo 2023 to 2025 class-within-industry blocks unchecked.
- Ruling 7. JV and legal-entity schedule totals stay not_schedule. Cost: JV blocks unchecked.
- Ruling 9. A twin is one amount under two member names of the class axis only, compared two-sided. Cost: a real twin on
  another axis is summed twice in T6 (none observed).
- Ruling 10. The block key of a label or sum aggregate carries the context's other members. Cost: block keys of label rows
  change again if a later task needs another shape.
- Ruling 15. T5 builds the block membership together with the layout rules (a plan change). Cost: none on scope.
- Ruling 18. Hint `equals_row_in_block` (the difference equals a printed row inside the block that is not a member). No
  cost stated; 10 blocks carry it.
- Ruling 20. Hint `scale_slip_1000` (a member read 1,000 times too large or too small, on the value as read). No cost
  stated; 0 real misses carry it.

Process rulings (one line): the T0 commit subject without a blank line was not amended; the T9 part 1 Sonnet implementer
stalled and was replaced by an Opus implementer; reviews of several fix rounds were done by the controller inline, not by a
second reviewer (each costs that a weak case survives to the next review).

### Implementers' rulings that change a value or a rule

Each is in its task report (`.superpowers/sdd/2026-11-30-totals-slice-plan/task-N-report.md`) and the baseline.
- T2: twins need a non-zero value and differ on one member each side (then ruling 9); the kept twin is the one the filing
  states first; the cash bucket's level is unknown (47); only a "total investments" or "total portfolio investments" label
  is a fund total; members and block keys drop the member prefix.
- T3: an entity-axis total in the filing's first schedule is not a JV schedule's own total (then ruling 14); a first cell
  with no letter or digit is no label; an empty finding key falls through to the next.
- T4: the nil branch of `heading_with_facts` (not in the brief); the kind level from member evidence only (versions 1 and 2
  were dropped after seeing results); version 4 adds `member_match`.
- T5: members include unpublished printed positions (printed basis); `line_item` status; twins get no block; a layout rule
  comes before the general step; openings are taken back over "(continued)" repeats; rules are open-dated.
- T6: the holdout record is a source, not a seed (CIKs may not sit under `seeds/`); `equals_adjacent_row` also looks at
  printed total rows; "equal" for hints is within one printing unit; the fund-total block is the first-schedule block equal
  to the filed total; the warn tests never fail the build (`over_ceiling` marks a rise); since 2026-12-01 (ruling 26) the six per-fund tests return a row only above their ceiling, so a WARN from them means a rise.
- T7: drop, duplicate and move act on one block, change on the position's value everywhere; the move target is the next
  block of the same level and kinds; the scale-slip hint is not given to a member `equals_one_member` already names.
- T8: finding id is `<model>:<model id>`; `seen` values are exact decimal text; text findings keep the position count
  (then ruling 21); states `fix_recorded` and `not_produced`; record order, not `at`, decides which decision wins.
- T9: spans over 60 rows go compact (35 of 109 bundles; 6 seeded bundles hide the seeded row's cells); the parser accepts
  working text before one final object (the controller's change after the pilot).
- T10: `published_row_sum` is this layer's corrected sum; `fund_total_agreement` uses this layer's row-sum check;
  `blocks_partial_or_empty` added; fund-dates with blocks and no mart row stay out of the mart (warn test).
- T11: a printed line member counts its printed value on both sides; decimal sums, tolerance 0; a member with no production
  row makes production not_tied, not not_comparable.
- T12: see "T12" in the baseline's final section (the sweep, the parked fixes).

### Open for the owner, in order

1. The agent's proposals of the paid run (64 real findings where both orders agree: rounding 48, layout rule 15,
   cannot_tell 1). Proposed (ruling 24, 2026-12-01): record 54 as ledger proposals with
   `scripts/totals/record_block_proposals.py`, and hold the 10 `rounding` proposals made on bundles whose member rows were
   compacted (cells not shown). On that bundle shape the agent read 0 of 4 planted small value changes correctly (it said
   `rounding`); where the seeded row's cells were shown it read all 3 correctly. So those 10 are unconfirmed. The script
   now holds them itself and refuses a line whose difference has changed since the bundle. Since review 2 (2026-12-01,
   important I1) it holds every agreeing line on a compacted bundle, whatever the cause: 19 (rounding 10,
   row_missing_from_data 7, row_in_wrong_block 1, cannot_tell 1; `q_tf_3_compact_bundles.sql`). Dry run 2026-12-01: 45 to
   record, 19 held, 0 refused. Said before (2026-12-01, first fix wave): "dry run: 54 to record, 10 held, 0 refused", the 9
   non-rounding compacted lines recorded. Or re-run the 10
   with full rows: about 1.1 to 1.7 USD for 20 requests, an estimate (`q_tf_6_held_bundles.sql`; the exporter needs a
   switch to keep every row full). A proposal decides nothing. (Said before 2026-12-01: "Record them in the ledger as
   proposals, yes or no", for all 64.) Owner decision 2026-12-01: proposals are recorded only after the ledger has a
   finding history. Nothing is recorded yet.
2. BCRED row c-6276: a money-market cash position ("Fidelity Investments Money Market Treasury Portfolio - Class I")
   printed inside the Verdelite JV schedule at 2025-09-30, published as the fund's (its context has no JV member). It makes
   40 findings (the JV's own totals become context_not_aggregate) and the schedule counts as the fund's. Possibly a JV
   holding published by mistake, here and likely in production. Not checked against the page.
   Correction 2026-12-01: "likely in production" was wrong. Production has no row for c-6276 on either basis
   (`cmp_row_set`: new_only on both). The page read confirms the row is the Verdelite JV's money-market holding (3,288
   thousand), tagged ", 1" instead of ", Verdelite JV LP" in this filing only. Resolved by the owner-approved dated
   rule `set_scope_by_label` in the BCRED wrapper copy (read-layer defects 1c): the row is the JV's, not published, and
   the 40 totals are entity_schedule_total again.
3. Ares 2023-09-30: no printed row of the schedule carries the fund total (filed 21,928.5M; the largest block and the
   largest printed total row are both 5,079.5M). The total row may be untagged or outside the tables read. Not checked
   against the page.
   Resolved 2026-12-01 (read-layer defects 1a): the fund total, the last industry subtotal and the last issuer
   subtotal are printed in a table of their own (table 58) after the last position, and that table was not read as a
   schedule table. `int_page_trailing_table` now reads it; the fund-total block ties (21,928.5M), 3 blocks added.
4. Dated layout-rule versions for Apollo 2023 to 2025 (869 blocks with no membership: rule 4 and 6 aggregates with no
   kind) and the older HPS layouts (677 blocks: unlabelled industry subtotals), each losing the filings it is written from
   as holdout; or leave them unchecked.
5. Text-finding decisions reopen when the group gains a position (205 text findings; ruling 21), or the example only (a
   decision would then cover positions nobody reviewed). Owner decision 2026-12-01: text findings keep reopening when
   their group gains a position.
6. The two production defects in AGENTS.md (HPS about 6 pct over its filed total; BCRED dropping 11 positions) are not in
   the production build `cmp_row_set` reads: HPS's published sum equals its filed total at 2026-03-31, and BCRED has every
   published position this layer reads outside cash. The AGENTS.md line may be stale; the owner edits AGENTS.md, not an
   agent. (Production's data is the build `cmp_row_set` reads, not re-dated here.) Caveat (baseline T11): the HPS
   overshoot may have been on another basis, for example JV schedule rows, which this check does not test. "May be stale"
   is not "fixed".
7. Ruling 22, the macro fix: every fund was treated as ex-cash since D16 (`e1df3d6f`). Fixed; no tie changed. Confirmed
   by the owner 2026-12-01. It moved two numbers, not only labels (review 2 minor 7): Apollo 2023-03-31 and 2023-06-30
   `difference_to_filed_on_basis` is now 2,000 and 1,000 (with cash), from 0 and -1,000 (inferred from the ex-cash
   column), both inside the 500,000 tolerance.
8. Push `warehouse-totals` and open the pull request into `dev`. Nothing is pushed.

### Not done

- Note-table class totals (old part C), by the owner's decision: 2,666 rule-10 aggregates sit only in note tables and are
  counted, not checked.
- The computed all-in rate (base rate plus spread): a later piece of work.
- JV look-through: JV and entity schedule totals stay unchecked (rulings 7 and 12); the owner deferred look-through on
  2026-11-30.
- Uncovered layouts: 1,578 blocks with no membership (Ares 6, BCRED 19, Blue Owl 7, Apollo 869, HPS 677), 10 layout
  findings.
- Not exercised in the CI fixture (unit tests only, or not at all): the T5 layout rules (the fixture fund has no
  `block_layout` rule; its blocks run on the general steps), `cmp_block` and the T10 mart columns (they read production or
  the marts and are not built in CI; `cmp_block_cases` runs as a unit test), the baseline ceiling tests (excluded by path),
  a re-filed quarter (ids shown stable only on invented rows), the paid agent (pytest drives it with a fake package).
- The class vocabulary CSV (`scripts/text/class_vocabulary.csv`) is byte-bound by its generator's `--check` like the layout
  rule file but is not `-text` in `.gitattributes`; T12 marked only the layout rule file (the brief's scope).
- The HPS `line_member` key `cash` is generic (any HPS total labelled "Cash" becomes a line). Narrow it to the JV schedule
  in the next dated rule version (review minor 11, 2026-12-01; not a small fix: a wrapper rule version and a reload).
- Known limits from review 2 (2026-12-01), no code change:
  - A check repair closes when the finding disappears; nothing names the repair that was made (no `fix_ref`), so an
    upstream loss of rows that removes the finding closes it too.
  - `check_repaired` wins over `id_changed` (`ledger_orphan_decision.sql`, `ledger_state.sql`): a check-repair finding whose
    id merely changed is labelled `check_repaired`; the new id is open, so nothing is hidden, but the reason is wrong.
  - The total-row finding id's ordinal fallback (`id_schedule_key`) is keyed per filing (accession) but the grouping is per
    fund and report date, so an amendment of one date can split one finding into two ids. The schedule-identity steps are
    copied from macro `block_check`, not shared, and can drift.
  - The macro fix of ruling 22 moved two Apollo numbers (2023-03-31, 2023-06-30 `difference_to_filed_on_basis`) inside
    tolerance, not only labels.

### Row coverage (2026-12-01, branch `warehouse-row-coverage`)

Published positions in no determined block are now a finding per fund and date (`int_row_coverage_finding`, in the
ledger), and `fact_fund_period` carries coverage shares. On dev: Apollo 15 dates, Blue Owl 2, Ares 2, BCRED 1; most clear
when the read-layer defects branch (PR 27) merges: rebase this branch then and lower `row_coverage_findings_max`. Blue
Owl's two dates stay: the commitment rows after the swaps table are published, as production does, and the filed total
includes them; the fix is a dated layout rule adding them to the fund-total block (later, with remediation). Counts:
`docs/baseline_totals_2026-11-30.md`, section "Row coverage".

### Slice I (industry), 2026-12-02: planned, not built

Branch `warehouse-slice-i` (off `dev` 3d3078dd). Plan `2026-12-02-text-slice-i-plan.md`; the owner answered its five
questions the same day (section "Owner answers"). Measurement queries `scripts/text/q_i0_*.sql` (run with
`scripts/slice5/run_sql_db.py target/warehouse.duckdb <file> 60`). Not started: the owner's go on the build, and PR 27
(read-layer defects) merged into `dev` first, then rebase this branch. State of the other branches at hand-off:
`warehouse-row-coverage` (b811a1f4, local, never pushed: rebase after PR 27, lower `row_coverage_findings_max`, then
ask to push); PR 27 and PRs 28 to 32 (review fixes) open on GitHub.

### Next

1. A written procedure to onboard a new fund (wrapper copy, layout rules from two fitted filings, holdout record,
   acceptance run, ledger).
2. Slice I (industry: what an industry heading means), using the same block check: industry subtotals are the blocks that
   test it.
3. Then F (footnotes), then slice 6.

## State after the read-layer defects, 2026-12-01

Branch `warehouse-read-defects` off `dev` at `3d3078dd` (the totals slice merge). Local commit, not pushed. Account and
every count: `docs/baseline_totals_2026-11-30.md`, section "Read-layer defects".

Owner direction 2026-12-01: replace production in due time, not now; wrapper induction and ledger remediation later; next
are the read-layer defects, then the row-coverage finding, slice I as planned (heading path, Apollo label, sector mapping),
F, slice 6.

### What is built

- 1a, global: `int_page_trailing_table`. A table of aggregate rows directly after the last position table is read as part of
  the schedule (`int_page_table.table_kind` trailing_totals). One table today (Ares 2023-09-30 table 58); its fund total
  ties.
- 1b, dated fund rule (owner approval): action `aggregate_without_term_fact` (`int_role_fund_aggregate`, role_rule 11). Apollo
  2023-03-31 to 2025-03-31: 155 subtotals and fund totals tagged on an identifier member are aggregates; Apollo's fund total
  is now checked on all 9 dates (exact on 4, 1 unit on 4, 6 units on 2023-09-30 from the Insurance subtotal).
- 1c, dated scope rule (owner approval): action `set_scope_by_label`, and `sel_accession` honoured by every scope rule.
  BCRED c-6276 is the Verdelite JV's; the 40 JV totals are no longer findings.
- 1e: owner items 2 and 3 of "Open for the owner" above are corrected and resolved.

### Open for the owner

1. Blue Owl 2024-12-31 and 2025-03-31 (1d): the unfunded commitments table (462 rows, about -9.7M at 2024-12-31) is read as
   published positions on those two dates only, and sits in no block because the swaps table splits the schedule. The filed
   total includes them. Are commitment rows positions? If yes, they need to join the fund-total block though the total row
   prints before them. A later branch; production's treatment not checked.
2. Apollo, still unchecked in the window: 84 unlabelled issuer subtotals (no layout rule covers 2023 to 2025; a second
   layout finding) and the 869 label and sum aggregates there before. A dated Apollo layout rule is the remediation work
   the owner put later.
3. Apollo 2023-09-30 row 559 ("Total Independent Power & Renewable Electricity Producers") is printed on a Genesys loan's
   context: a filer tagging error, left a finding (context_unresolved).

### Next

The row-coverage finding (new branch, needs the owner's branch confirmation), then slice I.

## 2026-12-07: Blue Owl commitments schedule on 2024-12-31 and 2025-03-31 (branch `warehouse-blue-owl-commitments`)

Owner item 1 of "Open for the owner" above (1d). Owner ruling 2026-12-01: the commitment rows stay published.

- Cause (measured, replaces "the swaps table splits the schedule"): the commitments schedule is a second schedule on every
  date from 2024-12-31. The existing `other_schedule` rules name its headings as printed from 2025-06-30
  ("<affiliation> - debt commitments"). On 2024-12-31 and 2025-03-31 the headings are "<affiliation> - delayed draw debt
  commitments" and "<affiliation> - revolving debt commitments", so no rule added the rows to any block.
- Fix: three dated Blue Owl layout rules in `scripts/totals/layout_rules.json` (30 rules now, Blue Owl 13). No model, macro or
  amount changed. (Later the same day, owner request: two more rules for the "(note 7)" lines of 2025-06-30 and 2025-09-30; 32 rules, Blue Owl 15. See the end of this section.)
  - `other_schedule`, 2024-12-31 to 2025-03-31: the fund total holds the four delayed draw and revolving sections.
  - `other_schedule`, 2025-03-31: the commitments line "(note 7)", the debt total and the affiliation total of
    non-controlled/non-affiliated hold that affiliation's two sections.
  - `label_heading` opens nothing, 2025-03-31: the commitments line holds no row of the main schedule.
- Holdout: both filings (0001812554-25-000009, 0001812554-25-000030) were holdout filings and are now `fitted` in
  `scripts/totals/holdout_2026-11-30.csv` (README, Holdout discipline). Their 129 blocks (63 and 66) are no longer unseen evidence;
  the 99.2 pct holdout tie rate of 2026-12-01 was not re-measured.
- Measured on the full build (before: the build of 2026-12-01; the only existing blocks that changed are these 5):
  - 2025-03-31: row 667 (commitments line, -12,008) no_membership -> ties with 240 members; rows 668, 765 and 813 (fund
    total) not_tied by 12,008 -> tie.
  - 2024-12-31: fund total row 1501 not_tied by 9,837 -> not_tied by 89, with 220 commitment rows added.
  - Blue Owl ceilings: `block_no_membership_max` 7 -> 6, `block_not_tied_max` 7 -> 4.
- Results: full build `PASS=1888 WARN=146 ERROR=0 TOTAL=2034`; `warehouse/pytests` 569 passed. Not run: the CI fixture
  (no model changed), production's suite, `diff_outputs.py --semantic` (nothing under `pipeline/` or `data/output` changed).

### Open for the owner

1. 2024-12-31, 89 left on the fund total: page row 1729 (KABAFUSION Parent, LLC, first lien revolving loan, fair value (89))
   carries three tagged facts but is not a placed position. The printed "Total Portfolio Company Commitments" (9,837) on row 1823 is not a block. Why
   the reader does not place the row is not established. A row-coverage matter.
2. DONE the same day (owner request): the three commitments lines "(note 7)" of 2025-06-30 and 2025-09-30 (rows 711; 713 and 830). The
   totals above them already tied. See "Added the same day" below.
3. A member worth 0 cannot be checked: the two non-controlled/affiliated commitment rows on each date are 0.

A tie is consistency, not correctness. No page was read by a person; rows were read as query output.

### Added the same day (owner request): the "(note 7)" commitments lines of 2025-06-30 and 2025-09-30

- Rules: the `label_heading` opens-nothing rule now runs 2025-03-31 to 2025-09-30 and names both affiliations' lines; two
  `other_schedule` rules give each line its affiliation's "debt commitments" section (non-affiliated 2025-06-30 to
  2025-09-30, affiliated 2025-09-30). 32 rules, Blue Owl 15.
- Holdout: filings 0001812554-25-000052 and 0001812554-25-000081 also move to `fitted`. Blue Owl now has 6 fitted filings
  and 8 holdout; the holdout tie rate was not re-measured.
- Measured (second full build, `PASS=1888 WARN=146 ERROR=0 TOTAL=2034`; pytests 569 passed): row 711 (-10,298, 234
  members), row 713 (-12,141, 262 members) and row 830 (-7, 2 members) go from no_membership to ties. Eight existing blocks
  changed in all (these 3 and the 5 above), none outside Blue Owl. Blue Owl ceilings: `block_no_membership_max` 3,
  `block_not_tied_max` 4, `block_layout_findings_max` 1.

## 2026-12-07: row coverage rebased onto dev (branch `warehouse-row-coverage`)

Replayed onto `dev` at `d5462c2f` (after PRs 27, 24 and 33). Re-measured with `scripts/totals/q_rc_1_findings.sql` on a full
build (`PASS=1904 WARN=146 ERROR=0 TOTAL=2050`): rows_not_in_block findings Ares 1 (was 2), BCRED 0 (was 1), Blue Owl 0
(was 2: the 2024-12-31 and 2025-03-31 commitment rows now sit in the fund total's block), Apollo 6 (was 15; 10 rows, one or
two a date from 2025-06-30). `row_coverage_findings_max` lowered to those counts. The "Row coverage" section of
`baseline_totals_2026-11-30.md` keeps the 2026-12-01 counts.

## State after text slice I (industry), 2026-12-07 - READ THIS FOR THE INDUSTRY WORK

Branch `warehouse-slice-i`, local commits `a4364e76` (I0) to the task I9 commit, on top of `c1933a13` (plan and hand-off), which
sits on `warehouse-row-coverage` (PR 34, open; `dev` d5462c2f after PRs 27, 24 and 33). Nothing is pushed. Owner go 2026-12-07.
Account of each task with every count and its query: `baseline_text_industry_2026-12-02.md` (sections 1 to 16; section 17
"Summary and limits"). How it works: README section "Industry". Departures from the plan: the plan's section "As built".
This supersedes "Slice I (industry), 2026-12-02: planned, not built" above.

Final results (task I9): full build `Done. PASS=2103 WARN=147 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=2250` (log `logs/slice_i_I9_build.log`); `warehouse/pytests` 677 passed; CI fixture build
`PASS=1598 WARN=6 ERROR=0 TOTAL=1604`, step 7 `PASS=159`, step 8 `PASS=126`, finding ids identical across two builds (names 2, class
2, class constraints 2, total rows 4, blocks 3, row coverage 2, industry 1); the three rule generators' `--check` clean. For
"finding ids identical across two builds" the CI fixture's comparison is the evidence, as slices L and C recorded it
(`ci/README.md`, step 8); no second full build of the five funds was run. Start of the
slice (base 1de8eeee): `PASS=1904 WARN=146 ERROR=0 TOTAL=2050`, 569 pytests. WARN rose by one over the slice: the
`no_op|held_for_owner` correction count, which warns at its ceiling like its siblings (task I6).

**What this slice does not show.** A position graded `checked` sits in an industry block that ties to the filer's printed subtotal
and whose label or tagged member names the same industry. That shows the rows add up; it does not show the industry is right. Only
the `member_string` route tests the name independently of the heading read; the label and member_rule routes agree by construction.
Every GICS mapping is an unreviewed draft copied from production's label cache; the company sector is production's label. Agreement
with production is consistency, not correctness. No page was read by a person.

**Final fix wave, 2026-12-08 (after the whole-branch review).** The route order was changed on 2026-12-08: `member_string` is now
recorded before label, then member_rule (label came first before and hid `member_string` where both held). The grade did not
change (checked per fund as in the table below); the share checked by an independent name test rose for the funds whose blocks
carry both a label and a naming member: Apollo checked by `member_string` 4,356 of 4,357 (was 0), latest-date share 96.43 pct (was
0); HPS 4,280 of 8,158 (was 2,790), latest-date share 91.56 pct (was 0; label 6.39). Earlier statements that Apollo's and HPS's
latest quarters rest on the label route alone were wrong. Even `member_string` is a string test between two things the same filer
wrote. Also: new column `label_member_differ` (5 blocks); a structural pytest guard on the printed-industry path (5 tests;
accepted routes to production: `int_row_corrected`, `int_field_corrected`, `int_name_corrected`); the `wh_position_matched` limit
(2 rows bridged to another context id); HPS layout rule note reworded (rule id `6d79d4238aa03c81` to `ac09cdbb818233e0`, nothing
pins it); `no_name` for a null label key; sheet tag `text_is_a_gics_name_unmapped` (10 texts). Build
`Done. PASS=2103 WARN=147 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=2250` (log `logs/slice_i_final_fix_build.log`); pytests 682 passed.
Queries `scripts/text/q_fin_*.sql`; baseline sections 10, 16 and 17 carry the corrections.

### What is built

| Task | What | Models |
|---|---|---|
| I0 | Measurements, no model (baseline sections 1 to 7) | queries `q_i0_*` |
| I1 | Rule kinds `industry_heading` (level, not-industry texts) and `industry_member`; owner sheet I1 | `int_industry_heading_rule`, `_heading_not_industry`, `_member_rule`, `_heading_match` |
| I2 | The read and the issuer fill; corrected-page read | `int_industry_read_ungraded`, `int_industry_corrected_page`, `int_industry_held`, `int_industry_finding` |
| I3 | The industry block check as grade; HPS unlabelled subtotals; member rule dates; owner sheet I3 | `int_industry_block`, `int_industry_read` |
| I4 | Freshness listing | `int_industry_freshness` |
| I5 | Rule kind `industry_gics` (266 drafts), seed `gics_hierarchy`; owner sheet I5 | `int_industry_gics_rule`, `int_industry_gics` |
| I5b | Company path from production's company cache | `stg_company_gics`, `int_industry_company_gics`, `int_industry_gics_differ` |
| I6 | The 328 industry corrections as a test set; owner list I6 | `int_correction_industry`, `int_industry_corrected` |
| I7 | Against production, one cause per difference | `cmp_industry` |
| I8 | Marts: `wh_*` columns on `fact_observation`, eight shares on `fact_fund_period` | `int_industry_fund_period_share` |
| I9 | CI fixture cases, test sweep, hardening of four tests, records | tests, docs |

Commits: `a4364e76` I0; `138ef8f2` I1; `54217e1d`, `cbf821f2` I2; `64cfac7b`, `9d870167` I3; `8ed325f8`, `28bee32d` I4; `af3077a1` I5;
`a308e6e4`, `ea3c498a` I5b; `24410329` I6; `6b9ddeea`, `95ac6000` I7; `f73099be` I8; then I9.

### Counts (section 17 of the baseline, `q_i9_1_summary.sql`, `q_i9_2_cmp_summary.sql`)

| Fund | Published | Printed | Filled | Empty | Checked (label / member_rule / member_string; route order since 2026-12-08) | Text sector | Company sector | not_yet_explained |
|---|---:|---:|---:|---:|---|---:|---:|---:|
| Ares | 21,201 | 21,191 | 21,201 | 0 | 21,022 (0 / 3,222 / 17,800) | 18,663 | 3,974 | 0 |
| BCRED | 15,530 | 15,336 | 15,459 | 71 | 13,516 (0 / 753 / 12,763) | 15,215 | 9,864 | 0 |
| Blue Owl | 10,527 | 8,229 | 10,479 | 48 | 8,223 (0 / 749 / 7,474) | 10,311 | 8,354 | 1 |
| Apollo | 8,084 | 8,064 | 8,064 | 20 | 4,357 (1 / 0 / 4,356; was 4,357 / 0 / 0) | 7,884 | 3,388 | 0 |
| HPS | 8,442 | 8,161 | 8,161 | 281 | 8,158 (76 / 3,802 / 4,280; was 1,566 / 3,802 / 2,790) | 7,101 | 4,195 | 113 |

Industry findings 9 (55 held rows; baseline section 10). Corrections: 101 reproduced, 227 held for the owner, 0 applied. Every
ceiling var the slice added or moved equals its count on the final build (`q_i9_3_ceilings.sql`, baseline section 17); none drifted.
Holdout tie rate of the totals layer re-measured (README, "Totals"): 8,381 of 8,456 (99.11 pct; 99.2 pct as accepted 2026-12-01).

### Decisions made during the build

- Owner, 2026-12-07: no fill from production; rows the two issuer steps cannot fill stay empty (replaces step 3 of owner answer 4).
- Controller rulings; the owner has NOT confirmed these:
  - the models are named `int_industry_*`, not `int_text_industry_*` (guard pytest `test_no_text_model_reads_production`; slice C
    ruling 17 precedent). Cost if wrong: a rename;
  - owner answer 5 governs task I6: corrections that differ from the printed industry are listed, none applied. Cost: corrections
    stay unapplied until the owner reads the list;
  - slice I is based on the row-coverage branch (PR 34, open), because the marts reconcile to `int_row_coverage`. Cost: a rebase if
    PR 34 changes before it merges;
  - the freshness comparison key is `page_heading_key`, so "&" against "and" is a visible rename. Cost: extra rename rows where a fund
    flips the two;
  - HPS unlabelled subtotals open at the nearest level-0 heading (the existing layout), not at the heading the tagged member names;
    fitted from two filings, 545 of 545 holdout blocks tie. Cost if the owner meant the member to choose: a new layout;
  - GICS rule rows are drafted only from production's label cache through a gate; case-folded cache matches are accepted and marked
    `_casefold` (the implementer's choice, kept). Cost: 17,062 positions rest on a case-folded match;
  - task I8: `fact_observation` keeps production's rows, warehouse columns joined as `wh_*`; shares on `int_row_coverage`'s basis.
    Cost: the fact shows only positions production also holds;
  - task I0 ran no full build: it added only queries and documents, and the database was current at the base (1de8eeee). Cost:
    none unless I0 had edited a model;
  - pre-flight: task I0 must list every Blue Owl commitment form, including the delayed draw and revolving forms of 2024-12-31 and
    2025-03-31 (PR 33), not only "debt commitments" as the plan's row 2 named. Cost: none found; all 10 forms are in the rule.

### Open for the owner, in order

1. Sheet `docs/i1_industry_headings.csv` (319 rows): each text at the industry level and the rule's decision. Seven vehicle or
   financing texts are kept as industries (Ares "Investment Funds and Vehicles" 228, Blue Owl 2 texts 111, Apollo 3 texts 24, HPS 30).
2. Is HPS "Structured Finance" an industry? One rule change (the HPS `industry_heading` not_industry entries). It also decides the
   227 held corrections of sheet `docs/i6_industry_corrections.csv` and about 270 positions now with no industry.
3. Sheet `docs/i3_industry_members.csv` (58 member rules): 29 carry a string-test question (synonyms such as the three Ares renamed
   members, generic sector members mapped to one of several sibling industries, Blue Owl Automotive over two texts).
4. Sheet `docs/i5_industry_gics.csv` (297 rows): accept, change or map each draft. 29 texts are unmapped; 7 drafts differ from
   production's commonest sector; HPS "Alternative Energy" (exact draft Utilities, production Materials) is 87 of the 114
   not_yet_explained rows of `cmp_industry` (sector 29, industry group 29, company sector 29; `docs/i7_not_yet_explained.csv`).
   The other 27 not_yet_explained rows are all company_sector (`q_i9_4_nye_split.sql`): HPS "Electronic and Electrical Equipment"
   12 and "Real Estate and Investment Services" 2 (the only label evidence is a case-folded draft, which is never a label signal),
   HPS "Household Durables" 12 and Blue Owl "Investment funds & vehicles" 1 (the text is unmapped, so no rule); basis none_holds.
5. 3,772 positions (28 texts) whose sector draft rests on a case-folded `llm` or `fuzzy` cache row, which production's own label path
   does not reach for a printed heading.
6. The repository's GICS list (`data/reference/gics_hierarchy.json`, seed `gics_hierarchy`) may be older than current GICS (not checked
   against a current list). Ares "Consumer Staples Distribution and Retail" IS a group name in the seed; the gate refused its draft
   because one of its two cache rows, Food Distributors, sits in the seed under another group (Food, Beverage & Tobacco). Corrected
   2026-12-08 after the re-review of the final fix wave.
7. Should the warehouse reproduce production's company-name fallbacks (filed name, short name)? They would reach most of the 15,076
   positions where production holds a label the exact key misses; a rule for choosing between differing filed forms comes first.
8. Apollo: 51 issuer moves at 2025-03-31 in the freshness listing; no cause established.
9. Ares 2026-06-30: 9 positions lose "Technology Hardware and Equipment" because a company subtotal tagged on the industry axis
   (`arcc:A365RMHoldcoLLCMember`) is read as a section close (slice T4 rule). A totals-layer defect; not fixed.
10. Is a "list re-mapping" change kind wanted for HPS's 2025-12-31 switch to GICS (269 issuer rows, not renames)?
11. Not-industry lists are dated by era: a new commitments or joint-venture wording printed inside an open rule is read as an
    industry until a rule lists it; no check catches a missing entry.
12. The fact table cannot show every warehouse position: `fact_observation`'s rows are production's, so published positions with no
    production row have no `wh_*` columns: Ares 1,424, Blue Owl 808, Apollo 786, BCRED 31, HPS 0 (baseline section 16, `q_i8_1`;
    94,367.8 million of absolute fair value over all quarters, most of it 2026-09-30). Is a fact on the warehouse's own rows wanted?
13. Five tied blocks have a label and a member that name different things (`int_industry_block.label_member_differ`,
    `q_fin_2_label_member_differ.sql`): Apollo 1 ("Total Special Purpose Entity" over SpecializedREITsMember, route label), Blue Owl
    1 (member Education, label a debt-class total, route member_string), HPS 3 (member CommercialAndIndustrialSector by rule, label a
    second-lien total, route member_rule). Not findings; should either kind of disagreement keep a position from `checked`?
14. Sheet `docs/i5_industry_gics.csv`: 10 unmapped texts carry `text_is_a_gics_name_unmapped` (the text is itself a GICS name in
    the seed, e.g. "Real Estate Management & Development", "Household Durables"). Map them or not; no rule was added.
15. Confirm the controller rulings above; then push `warehouse-slice-i` and open the pull request (after PR 34).

### Deferred (minor, from the controller's ledger)

- I0: the sum check can only fail on duplicated rows, not a misclassified kind; section 1 counts exclude the borderline vehicle texts.
- I1: Blue Owl AutomotiveSectorMember over two texts not recorded as a decision in the rule note; stale test name in two comments.
- I1, FIXED in I3: about 50 member rules ran open past their last evidence, and the dead test checked the member only. In I3, 39 of
  58 rules got a closed `valid_to` (12 stay open, seen in the latest filing) and `industry_member_rule_dead` checks the (member,
  industry) pair (0 rows).
- I2: an empty-string issuer falls to `no_issuer_under_an_industry`; unit case c3 of `int_industry_corrected_page_cases` cannot
  fail; no case with one issuer key in two funds.
- I2, FIXED in I3: `concat_ws` dropped a null `valid_from` from the finding key; I3 coalesces it (no id changed: no rule has a null
  `valid_from`).
- I3: `int_industry_block` re-implements the name-key regex inline; five tied blocks where label and member disagree raise nothing;
  no ceiling test on industry findings (a rise shows only in the ledger).
- I4: two accessions on one date would be merged (none today); `label_changed` on rename rows is bool_or over issuers.
- I5b: the "bites" pytest tests the ancestor walk on a toy graph; no guard against a future held or finding model reading the
  company models; one mojibake issuer key in the no-cache CSV; 48 same-string rows between two counts unexplained.
- I6: the printed read is computed twice per build; the page key ignores spacing ("Health Care" = "Healthcare").
- I7: `non_industry_section` comes before the production-path causes on the text GICS fields (overlaps listed in baseline 15);
  `q_i5b_11` and `q_i5b_15` duplicate class logic.
- I7 fix round: the expected rows of unit test `cmp_industry_causes` do not list `cause_detail` or `production_gics_path_basis`
  (the data test checks `cause_detail`); the baseline does not give the 657 and 182 row figures the I7 re-review cites behind the
  signal order (several_sub_industries before gics_name and exact_draft_rule). Not re-measured in I9.
- Unresolved: plan-against-today drifts (Ares 391 vs 390 tied blocks; BCRED 15,530 vs 15,531 published); slice C's 5,719 against
  5,530 HPS positions under the printed labels.

### Next

Slice F (footnotes), then slice 6.

## Slice I owner rulings, 2026-12-09 - READ AFTER "State after text slice I"

Branch `warehouse-slice-i`, on top of a merge of `warehouse-row-coverage` 6c772b1a (PR 34; a merge, not a rebase: the worktree's
line-ending-only change on `data/overrides/bdc_xbrl_wrappers/0001287750.json` blocks a rebase and was left alone). Not pushed.
Final build `Done. PASS=2104 WARN=147 ERROR=0 SKIP=0 TOTAL=2251` (log `logs/slice_i_owner_rulings_1209_build3.log`);
`warehouse/pytests` 698 passed; the three rule generators' `--check` clean; `i5_redraft_check.py`: 53 identical, 218 same mapping by
the GICS name rule, 17 owner-accepted, 0 differ. NOT run: the CI fixture build (`ci/`), production's test suite.

Owner rulings in the live session of 2026-12-09, and what was built for each:

1. **Structured finance is not an industry; leave blank.** No rule change (already `not_industry`). The 227 HPS corrections that
   type "Structured Finance" get the new outcome `no_op|value_not_an_industry` (int_correction_industry: the position sits under a
   not_industry heading and the typed value is a text the fund's rules list as not an industry). `held_for_owner` is 0.
2. **A text that is itself a GICS name maps to that name** (new `draft_source` `gics_name`, function `named_gics` in
   `i5_draft_gics_rules.py`, tried before the cache; not for a sector name, which sits over several groups). 9 rows. HPS "Construction
   and Materials" is NOT one (an ICB name; the sheet tag `text_is_a_gics_name_unmapped` had counted it by a looser key).
3. **Fund, vehicle and financing texts are blank unless the underlying company's industry is known.** New not_industry kind
   `vehicle_or_financing` on seven texts: Ares "Investment Funds and Vehicles"; Blue Owl "Asset based lending and fund finance" and
   "Investment funds & vehicles"; Apollo "Asset Backed Securities", "Special Purpose Entity", "Financing"; HPS "Asset Based Lending and
   Fund Finance". Their four `industry_gics` rules were deleted. The issuer fill still runs: 14 of Apollo's 24 rows take the issuer's
   industry from another filing. Side effect: 7 Blue Owl commitment rows lose their fill (their issuer sits only under such a text).
   24 Apollo corrections typing these texts are `value_not_an_industry` too (reproduced 101 -> 77). Not asked again: "Asset based
   lending and fund finance" borrowers are finance companies, so Financials was arguable; the owner was told and did not change the ruling.
4. **All 58 member rules accepted** (the 29 with a string-test question were shown as 20 questions; `docs/i3_industry_members.csv`).
   Recorded here only: no rule or evidence text was changed. Blue Owl `AutomotiveSector` sits on two headings ("Automotive" by its own
   word, "Automotive services" by the rule); the owner accepted it knowing that.
5. **17 sector mappings accepted** (new `draft_source` `owner_accepted`; proposed by the agent from its own knowledge of GICS and ICB,
   NOT from the cache; evidence text says so). Two were flagged low confidence and accepted as proposed: Ares "Consumer Distribution
   and Retail" -> Consumer Discretionary (the heading merges a discretionary and a staples heading) and HPS "General Industrials" ->
   Industrials (an ICB mixed bucket). HPS "Gas, Water and Multi-utilities" -> Utilities disagrees with production (Energy).

Counts after the rulings (`q_i9_1_summary.sql`): every filled industry text maps (unmapped 4,190 rows -> 0).

| Fund | Published | Printed | Filled | Empty | Checked | Text sector |
|---|---:|---:|---:|---:|---:|---:|
| Ares | 21,201 | 20,963 | 20,973 | 228 | 20,794 | 20,973 |
| BCRED | 15,530 | 15,336 | 15,459 | 71 | 13,516 | 15,459 |
| Blue Owl | 10,527 | 8,118 | 10,361 | 166 | 8,112 | 10,361 |
| Apollo | 8,084 | 8,040 | 8,054 | 30 | 4,356 | 8,054 |
| HPS | 8,442 | 8,131 | 8,131 | 311 | 8,131 | 8,131 |

Ceilings moved to the measured counts, each with its reason in `dbt_project.yml`: industry_text_missing_max, industry_filled_missing_max,
industry_gics_unmapped_max (all 0), industry_freshness_moved_max (Apollo 127 -> 122), correction_outcome_max and
industry_correction_outcome_max, cmp_industry_max (34 numbers rose, all under an explained cause; not_yet_explained 114, unchanged).

Still open for the owner (from the list above, renumbered): 5 (3,772 positions on a case-folded llm or fuzzy cache row), 6 (the GICS seed
is incomplete: "Paper & Forest Products", a GICS industry, is missing from `data/reference/gics_hierarchy.json`; not compared with a
current list), 7 to 13 unchanged, the controller rulings (not confirmed), and: no accuracy figure exists for the industry read or the
sector mapping; a hand-read sample (about 200 rows by fund) was recommended before anything of this slice is published. Agreement
with production is consistency, not correctness, and 17 mappings now rest on an agent's proposal the owner accepted without a source.

## State after text slice F (footnotes), 2026-12-10 - READ THIS FOR THE FOOTNOTE WORK

Branch `warehouse-slice-f`. Plan and its dated addenda: `docs/2026-12-09-text-slice-f-plan.md`. Accounts, in order:
`baseline_text_footnote_model_pilot_2026-12-09.md`, `..._model_full_2026-12-10.md`, `..._f0_2026-12-10.md` (marker
locations, wording families, parser version 4), `..._link_f1_...`, `..._rules_f2_...`, `..._status_f3_f7_...`.
**What a person still has to look at: `docs/slice_f_owner_review.md`.**

What exists:

- Filed parser version 4: table `text_block` (the prose outside tables) and the text printed before each footnote. The
  shared `warehouse/data/filed` is version 4.
- The link: `int_footnote_printed` (each printed footnote, its number, its list) -> `int_footnote_table_list` ->
  `int_footnote_mark` (markers on position rows) -> `int_position_footnote` (marker route and tag route, grade, the cause
  where only one route has the link). `int_footnote_placement` and `int_footnote_scope` say where a footnote's number is
  printed and so what it applies to. Positions come from `int_footnote_position` (read, and published by a correction).
- The meaning: seed `footnote_status`; rule kind `footnote_status` in the wrapper copies (readings loader version 18), keyed
  on the fund and the wording family (macro `footnote_family`, FROZEN); `int_footnote_rule`, `int_footnote_class`.
- The result: `int_position_status` (every status), `int_position_nonaccrual` (nonaccrual, accruing, unknown),
  `int_position_status_check` (against the share the fund states), `cmp_nonaccrual` (against production),
  `fact_observation.wh_nonaccrual_*` and `wh_non_qualifying*`.

How to take a new quarter:

1. `.\warehouse\parse.ps1` (new filings only), `.\warehouse\load_readings.ps1`, `.\warehouse\dbt.ps1 build`.
2. If `int_footnote_unclassified_fund_ceiling` fails: a wording not seen before. From `warehouse/`:
   `scripts\text\f2_export_family_items.py target\warehouse.duckdb`, then the drafting run
   (`scripts\text\footnote_model_test\run_rules.py claude ...`: PAID, needs the owner's go and a cap), `... sheet ...`, the
   owner's rulings into `docs/f2_family_rulings.csv`, `f2_draft_footnote_rules.py`, `footnote_rules_to_wrappers.py`, load,
   build.
3. If a marker, label, difference or not-tied ceiling fails: the test's own comment says what it counts; the rows are in the
   model it names. A ceiling is never raised without a cause written beside it in `dbt_project.yml`.

Adding a status: one row in seed `footnote_status`, the drafting run (it asks one question per seed row), rulings, rules.
No model changes; `issuer_commitment` and `non_qualifying` were added that way.

Not built: schedule-wide and section notes applied to positions (BCRED's restricted note); a check for unfunded against the
funds' stated commitments; a non-accrual check for funds that state the figure only in a table; PIK from footnotes (no
footnote of these funds gives it).

Owner rulings of 2026-12-11 (after the review reading, `docs/slice_f_owner_review.md` Parts 3 and 4): a status needs the
footnote's number printed on the position's row; the filer's tag alone gives none, and `int_position_status_tag_only` lists
what that leaves out (8 non-accrual rows production still carries). 317 rules, 88 owner-ruled.

## 2026-12-01 - Follow-up to PR #22: correction input isolation

- A failed or no-op filed principal trial can no longer supply the dollar principal, FX rate or shares to a row where an independent cost correction applies. The accepted cost and accepted principal paths keep working. The new dbt unit test checks all three cases and their provenance.
- B2 `set_interest_to_cash` now replaces `interest_rate` with kind `cash`, as the production applier does. It no longer adds an independent cash-pay observation beside the old rate. A loader-to-rate regression checks old rate 9, cash correction 8 and PIK 2 produce all-in 10 and cash 8. Independent conflicting observations still fail the existing rate check.
- Reload readings with loader version 16 before building: the B2 rate correction's field and content-derived id change. No production store, output or public site data is changed by this PR.
- Impact screen: read-only query of `.claude/worktrees/warehouse-dbt/warehouse/target/warehouse.duckdb`, last modified 2026-12-01 20:11:44 local. Zero non-applied filed principal corrections with an applied filed peer; one B2 cash replacement, zero with an existing rate tag or manual rate correction. This is a local warehouse build, not production acceptance or a filing-level correctness claim.
- Boundary: this guard preserves the previous dependent values rather than replaying every combination of accepted/rejected inputs. Simultaneous cost-driven shares/par reinterpretation and failed principal input, and cost-to-principal dependency isolation, remain separate cases requiring a broader accepted-input replay design. No such principal/peer combination was found in the inspected build. The existing conservative conflict screen remains in force for overlapping manual and B2 corrections.
- Local checks: 569 warehouse Python tests passed; one existing CRLF-sensitive vocabulary generator check failed on Windows and passed after restoring that file's committed LF representation (no content diff). Two targeted dbt tests passed, including the new principal regression. Full fixture verification is delegated to this PR's GitHub warehouse job because another local fixture build was already running. Production suite/rebuild not run. Semantic diff attempted in the isolated worktree, unavailable because production outputs and baseline are absent.

## 2026-12-14: slice 6 opened (branch `warehouse-slice-6`); R2b signed

- S0 (measurements) is done: `docs/baseline_slice6_s0_2026-12-14.md`. The owner's rulings on it are in
  `docs/2026-12-11-slice-6-plan.md`, section "Owner rulings after S0"; where they differ from the spec they govern.
- **R2b signed by the owner, 2026-12-14** (seed `class_value_rule_signed`): spread = the PIK rate on a debt row with a
  printed reference rate, under the fund's margin reading. 303 positions (Blue Owl 215, HPS 88). `int_field_classed`
  now differs from `int_field_corrected` on those spreads. No mart reads `int_field_classed` yet (slice 6, S2).
- **R2a signed by the owner, 2026-12-14:** all-in rate = the PIK rate and cash leg = 0 on a debt row with only a PIK
  tag and no printed reference rate. 487 positions (Ares 291, Blue Owl 75, HPS 62, Apollo 59;
  `scripts/slice6/q_signed_applied.sql`). The 15 rows at 0.48 are one Blue Owl position (Hercules Buyer, unsecured
  notes) whose page prints "0.48% PIK" in every quarter (`scripts/slice6/q_r2a_low_rate.sql`); read from our own
  page text, not by a person.
- **R3a deferred to slice 8 by the owner, 2026-12-14:** whether a PIK dividend on preferred equity is an all-in rate
  is decided where the all-in rate is defined for every class. Production's income formula
  (`pipeline/index_returns.py`) treats preferred equity as income-bearing on the all-in rate, but that is
  production's code, not a filing, and returns are out of scope here.
- Not signed: R2a_unsure_basis (13), R3a (834), R3b (214), R1a to R1d, R4. They enter the ledger as owner items
  under plan task S10a.

## State after slice 6, 2026-12-15 - READ THIS FIRST FOR THE LEDGER AND THE OBSERVATION TABLE

- Branch `warehouse-slice-6`, local commits, NOT pushed. **The owner's go is needed before a push or a PR into `dev`.**
- The account is `docs/slice6_account_2026-12-15.md`: what exists, the numbers, every owner decision, what moved to
  later slices, what is open. The plan's "Owner rulings" sections govern over the spec's section 2.
- Final build: `PASS=2711 WARN=2 ERROR=0 TOTAL=2713`; pytests 786; the two warnings are deliberate (two block layout
  counts above their recorded number since before the slice).
- The ledger: 488 findings, all open, no decision recorded. `docs/ledger_status.md` is generated by
  `scripts/ledger_status.py` after a build (`--check`).
- How to record things: a signature with `ledger/record_signature.py` (the owner's instruction quoted; the seed is
  bound to `ledger/signature_hash.txt`); a side observation with `ledger/record_observation.py` (raise, confirm by a
  query and not by the raiser, reject with a reason). Never edit those files by hand.
- Rules for the next slices: no ledger rule reads production's values, ids or files; a count is taken on the final
  value; a pinned test fails when its count moves either way (`macros/pin.sql`, var `pin_reason`); no ceiling is
  raised; a new check belongs to the rule-coverage slice, not to a plumbing slice.
- What comes next, in order: spec `docs/2026-12-11-slices-6-7-spec.md` section 1.1. First: the owner's review of which
  open items a handful of global or per-filer rules would clear; then the footnote statuses slice; then slice 7.
- Build-time items the owner wants before widening beyond five funds: tune the 40 heaviest nodes; incremental builds
  by filing.

## State after the footnote statuses slice, 2026-12-17 - READ THIS FIRST FOR commitment_status

- Branch `warehouse-footnote-statuses`, local commits, NOT pushed, no PR. **The owner's go is needed before a push or a PR into `dev`.**
- The account is `docs/footnote_statuses_account.md`: the field and its corrected definitions, positions per fund, the Ares check repair,
  the commitments-table check, the rulings, what was not run, the limits. Spec `docs/2026-12-17-footnote-statuses-spec.md`.
- Final build: `PASS=2749 WARN=2 ERROR=0 TOTAL=2751` (the same two block layout warnings); pytests 796 passed. The ledger has 439
  findings (410 before, 29 added: 27 `marked_not_in_table`, 2 `undrawn_note_positive_value`), all open.
- `partly_drawn` does not say the row holds the undrawn part (true at HPS only). A blank is not "fully drawn". Read the limits section
  of the account before quoting a number from this field. Fair value over principal is not a price at HPS (principal is the whole commitment).

How a new quarter's wording gets its `undrawn` ruling (one Ares wording has it today; a wording that says nothing was drawn gets
`undrawn` only by the owner's ruling, never by the drafting run):

1. The new wording appears as a family row in `docs/f2_family_sheet.csv` (item id `F<fund>-<hash>`; see "How to take a new quarter"
   in the slice F section above). The owner rules it in the sheet's `owner_ruling` column as `statuses=undrawn+unfunded; about=position`
   (`undrawn` is always given together with `unfunded`). The sheet has `undrawn_proposed`, `undrawn_fwd` and `undrawn_rev` columns for the
   drafting run's own answer; they are blank until that question is asked of the model (PAID, needs the owner's go).
2. Put the same ruling on the same item id in `docs/f2_family_rulings.csv`, with the source ("owner <date>, live session: ...").
   Do NOT run `scripts/text/f2_write_rulings.py`.
3. From `warehouse/`: `.venv\Scripts\python.exe scripts\text\f2_draft_footnote_rules.py` (writes `scripts/text/footnote_rules.json`), then
   `.venv\Scripts\python.exe scripts\text\footnote_rules_to_wrappers.py` (writes the fund's `wrappers/<cik>.json`), then
   `.\load_readings.ps1`, then `.venv\Scripts\python.exe -m pytest pytests\test_footnote_rules.py -q`.
4. Build: `.\dbt.ps1 build --select int_footnote_rule+ int_footnote_mark+ int_undrawn_note_line+`. Check that K1 and N6 of that fund
   fall by the rows the note covers, and that a marked row with a positive fair value still fails.
5. A fund that prints its commitments table in a layout not seen before reads nothing: count its tables per filing in
   `int_commitment_company` (macro `commitment_table_layout`; `before_widening.md` item 12).

What is next, in order (spec `2026-12-11-slices-6-7-spec.md` section 1.1): the owner's go on the push and the PR into `dev`; then slice 7
(the reconciliation workflow; H5 and H6 of `slice_f_owner_review.md` stay open for it); item 4b there is the amounts work (the unfunded
amount per loan and a per-fund label for what `principal` means). The listing `in_table_not_marked` (481 positions, 280 company-filings)
is run by hand: `scripts/footnote_statuses/q_listing_in_table_not_marked.sql` with `scripts/slice5/run_sql_db.py`.
