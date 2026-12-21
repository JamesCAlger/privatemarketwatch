# Slice 7, Part 2: Gates, Signature Test and Event Log Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build, as plain code, everything the ledger-clearing loop needs except the models: the Part 1 carry-overs, the case folder, the fix package, the trial runner, the fifteen gates, the signature test, the event log and the harness checks for the judges.

**Architecture:** A new Python package `scripts/clearing/` holds the loop's plain code. One module (`facts.py`) holds every query against a build database; gates, the signature test and the case folder read facts only through it. The trial runner copies the fund's rule and correction files into an attempt folder, applies one fix package there, and runs Part 1's one-fund build on that copy; gates compare the attempt's database with the fund's baseline database. Two new dbt models fill gaps the gates need (the rows of a finding, the value before for every published field), and three views read the event log.

**Tech Stack:** dbt on DuckDB (SQL, Jinja), Python 3.13 in `warehouse/.venv`, pytest.

**Spec:** `warehouse/docs/2026-12-18-slice-7-part2-spec.md` (sections 1, 2 and 3), extending `warehouse/docs/2026-12-17-slice-7-spec.md`.

## What this plan covers

| Part 2 spec section | In this plan |
|---|---|
| 1 Carry-overs from Part 1 | Tasks 1 to 3, and spec corrections in Task 2 |
| 2 Case folder, fix package, trial runner, gates | Tasks 4 to 10 |
| 3 Signature test, event log, harness checks | Tasks 5, 11, 12 |
| 4 Hill-climbing procedure | not in this plan |
| 5 Review document and the 90 cases | not in this plan |

Nothing in this plan calls a model, runs an agent or a judge, records a decision or clears a finding.

## Decisions made in this plan

Each is a choice the specs leave open. "Cost if wrong" says what has to be redone.

1. **The loop's code lives in `scripts/clearing/`**, a package inside `scripts/`, because `scripts/model_map.py` scans `scripts/` for programs that read models. A new top-level folder would escape that check. Cost if wrong: a folder move and import changes.
2. **Every query against a build database is in one module, `scripts/clearing/facts.py`.** Gates and the signature test never name a model. Only `facts.py` has to be declared as an outside reader on the models it reads. Cost if wrong: one large module to split later.
3. **Gate, signature and harness cases are pytests on small hand-built databases**, which CI already runs. The CI fixture build gets one extra step that runs every `facts.py` query against the fixture's real database, so a renamed column fails CI. Cost if wrong: the hand-built databases test the gate logic, not the real models' meaning; the contract step checks only that columns exist.
4. **"Page" means a place in the filing's inline document.** The warehouse holds no printed page numbers (checked: no `page_number` or page break in `filed_parser/` or the models). A citation names the filing and one of: a schedule row (`row`, its `row_index`), a printed footnote (`footnote`, its `footnote_key`) or a text block (`text_block`, its `block_index`). Cost if wrong: if the owner wants printed page numbers, the parser must record page breaks and every citation form changes.
5. **The rows of a finding are its position rows**, from a new model `ledger_finding_row`. Findings with no position rows (block layouts, printed total rows, fund-level concept changes, side observations) get none. Closure gates C2, C3, C4 and C6 then answer `not_applicable`, which never passes a closure, so those findings always go to the owner. Task 4 counts them. Cost if wrong: a second route for row-less findings.
6. **The value before is given to the agent, not guessed.** A new model `int_position_value_before` states, for every published position and every field a warehouse correction may set, the value the way `int_correction_value_before` writes it. The case folder copies it. Cost if wrong: if the two models drift, new corrections are rejected `expected_value_differs`; a dbt test compares them on every correction target.
7. **Baseline and trial both build from copies** of `corrections/` and `wrappers/` in the attempt folder (new options `--corrections-dir` and `--wrappers-dir` on `one_fund_build.py`). The repository's own files are never edited by a trial. Cost if wrong: a few MB copied per attempt.
8. **The converter writes two things only:** `warehouse` corrections (one per fix line) and `reading_rules` entries whose action no generator script writes. Per-row wrapper sections (`untagged_values`, `relabelled_contexts`) are never written; an entry whose action a generator owns is refused (main spec section 4). Cost if wrong: an untagged-value fix lands at step `converted`, not `filed`, so no conversion rule runs on it.
9. **`removed` is recorded at record time.** `record_build.py` compares the run's full list of test ids with the previous history file's kept tests and writes the ids that are gone (`removed`), instead of storing all of about 2,400 test ids per build (about 170 KB per committed file). Cost if wrong: if a history file is missing or recorded out of order, a deleted test can still read `stopped`.
10. **Judge switches are keyed by check and outcome.** Seed `ledger_judge_check` gains a column `outcome` (`fix` or `close`); a judges `disposition` needs a `close` line for its check, a judges `fix_recorded` a `fix` line.
11. **A judges `fix_recorded` is allowed only on findings of kind `fix_only` or `disposable_citation`.** Kinds `owner`, `to_confirm` and `disposable` are refused. Cost if wrong: a `disposable` finding that a fix could clear goes to the owner (the safe direction).
12. **Tie-break:** the example text itself becomes the last tie key in macro `check_draft_finding`, and the three unordered `string_agg(distinct ...)` of `int_text_proposal_verdict` get an `order by`. This changes the `example` and `summary` text of some findings in the full build, not their ids and not `seen` (no check_draft source has `example` in `seen`).
13. **Notes item 7:** `target_not_position` wins over `conflict` in the step models too, so both models give the same label.
14. **Notes item 8:** `int_industry_corrected.correction_outcome` gains `rejected` (conflict or stale), and `cmp_industry` does not name a rejected correction as the cause.
15. **Notes item 9:** `rejected|b2_rate_replacement_incomplete` gets its own ceiling, 0 (a tightening: a new named test).
16. **Gate F7 norm:** the median of the fund's per-quarter averages of the field over the other report dates of the same build; fail outside the band 1/10 to 10 times, unless the baseline was already outside. Text fields: `not_applicable`.
17. **Gate F3 compares test statuses.** A test that passed in the baseline and does not pass in the trial fails F3. A test failing in both builds with a different count is listed as evidence, not a failure.
18. **C3's draw is made before the agent starts** and written into the case folder (`rows_to_read.csv`), with seed `sha256(batch_id|finding_id)`.
19. **Run record root: `warehouse/runs/<batch_id>/`**, one `events.jsonl` per batch, one folder per finding named `<check>__<id>` (a `:` is not allowed in a Windows path). The event views are switched off by var `clearing_events_enabled` until a file exists, as `build_test_change` was.
20. **Event field names:** OpenTelemetry GenAI names as written keys where one exists (`gen_ai.provider.name`, `gen_ai.request.model`, `gen_ai.response.model`, `gen_ai.usage.input_tokens`, `gen_ai.usage.output_tokens`); cache tokens and dollars under own names (no settled convention). The view renames them to snake_case. Cost if wrong: one rename.
21. **Thresholds are in `scripts/clearing/settings.json`** (the 5 pct, the factor 10, C3's 20/10/10, retries 2). The file is locked by gate F2; changing a value is a gate change, and loosening one needs the owner.
22. **Fund rebuild failure:** a package whose own F4 or F5 fails in the rebuild is taken out; if only F3 fails, the package accepted last is taken out and the fund rebuilt, at most once per package.
23. **Signature question 3 ("printed"):** a numeric value counts as printed when a number on the row, its headings or its linked footnotes, or the row's filed tag, times one of 1, 1/100, 100, 1/1000, 1000 or 1,000,000, equals it within half a printed unit; a text value when it appears in that text after spaces and case are normalised.
24. **Signature question 7 ("unsure"):** a changed row whose rule is a `class_value_rule` with basis `unsure`, a class text rule with an `unsure_other`, or a class correction with reason `class_basis_unsure_rule`. Rulings marked unsure have no store; the setting `unsure_rulings` lists their ids (empty today).

## Points for the owner

1. **Every accepted correction will move a pinned count.** `correction_outcome_max "applied|"` (1,741), `corrected_rate_changed_max` and the other bookkeeping pins are pinned in both directions (`tests/generic/baseline_correction_count.sql`, macro `pin_config`). A batch whose fixes apply therefore fails the full build until those pins move, and moving a pin needs the owner. Part 2 runs no full build with a fix, so nothing stops here; it must be settled before Part 3's first batch. Options: (a) the batch runner moves only the bookkeeping pins, by exactly the count its accepted corrections declare, and records it; (b) the bookkeeping pins count only the copied store, and warehouse corrections get their own measured lines. Recommendation: (b), as it keeps the copied store frozen and every pin a fixed number.
2. **Tie-break (Task 1) stops if a finding id or a pinned count changes.** Expected: only `example`, `summary` and list order move.
3. **Findings with no position rows can never be closed automatically** (decision 5). Task 4 reports how many there are among the 439 open findings.
4. **Citations name a schedule row, footnote or text block, not a printed page** (decision 4). The review document of spec 5.6 will show these. Confirm before Part 3.

## Global Constraints

- Work in the `warehouse-dbt` worktree, branch `warehouse-slice-7-part2`. Paths are relative to `warehouse/`; run commands from there unless a step says otherwise.
- One dbt build at a time on this machine. Selective builds while working. Exactly ONE full build, in Task 13.
- Warehouse-only work: no production test, no `pipeline/` rebuild, no `scripts/diff_outputs.py`, no frontend build (owner ruling 2026-12-17). No SEC download, no network call.
- No model call and no paid run. Nothing imports `claude_agent_sdk`, `anthropic` or `openai`. No agent, no judge, no decision recorded, no finding cleared.
- Nothing outside `warehouse/` and `docs/agent_changelog.md` changes.
- Never loosen a test, a ceiling or a pin to get a pass. Any needed change to one is a STOP: report and ask. Adding a ceiling of 0 or a new test is a tightening and allowed.
- No fund names or CIKs in SQL models (`pytests/test_no_fund_names_in_sql.py`).
- Never run bare `python -` or a heredoc into Python. ASCII only in log messages and written files.
- Never pip install into the shared `python`. Use `.venv\Scripts\python.exe`.
- A one-fund build never writes `target/warehouse.duckdb`; trial folders are under `target/scratch/`.
- Nothing under `scripts/clearing/` imports `ledger/record_decision.py` (`pytests/test_ledger.py` guards it).
- Every task that adds, removes or renames a model, or makes a program name a model, regenerates `docs/MODEL_MAP.md` with `.venv\Scripts\python.exe scripts\model_map.py` and declares the program in the model's `config.meta.outside_readers`.
- Stage files by name. Do not stage `footnote_statuses_account.md`, any `.sql` file that was untracked before this branch, or anything under `target/` or `runs/`.
- Commits are local; a push or PR needs the owner's go. Message: a subject line, then 2 to 4 lines of body, then exactly these two lines:

```
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01GzcZuqRUsrfSzX4u67YZP7
```

## File structure

| File | Task | Responsibility |
|---|---|---|
| `macros/check_draft.sql` | 1, 4 | Deterministic `example`; id expression as macro `check_draft_finding_id` |
| `models/intermediate/agent/int_text_proposal_verdict.sql` | 1 | Ordered lists |
| `seeds/ledger_judge_check.csv`, `ledger/record_decision.py`, `tests/ledger_decision_fields_valid.sql`, `tests/ledger_judge_disposition_kind.sql` | 2 | Judge switches by check and outcome; kind limit on a judges fix |
| `scripts/record_build.py`, `models/ledger/build_test_change.sql` | 2 | `removed` change |
| `models/intermediate/corrections/int_correction_screen.sql`, `macros/text_correction_conflict.sql`, `models/intermediate/industry/int_industry_corrected.sql`, `models/intermediate/compare/cmp_industry.sql`, `tests/int_correction_outcome_listed.sql`, `dbt_project.yml` | 3 | Notes items 6 to 9 |
| `models/intermediate/findings/int_finding_row_older.sql` (new) | 4 | The row lists of the ten older finding sources, moved out of `int_finding_size_older` |
| `models/ledger/ledger_finding_row.sql` (new) | 4 | One row per (finding, position row) |
| `macros/value_before_text.sql` (new), `models/intermediate/corrections/int_position_value_before.sql` (new) | 4 | The value before, for every published field a warehouse correction may set |
| `scripts/clearing/__init__.py` (new) | 4 | Package marker, `WAREHOUSE` path |
| `scripts/clearing/facts.py` (new) | 4 | Every query against a build database |
| `scripts/clearing/settings.json`, `scripts/clearing/settings.py` (new) | 4 | Thresholds as settings |
| `scripts/clearing/events.py` (new) | 5 | The one event writer, segment timer, reader, completeness check |
| `models/ledger/clearing_event.sql`, `clearing_event_segment_summary.sql`, `clearing_event_finding_summary.sql` (new) | 5 | The event log as a view, and its two summaries |
| `scripts/clearing/runs.py` (new) | 5 | Run record paths |
| `scripts/clearing/case_folder.py` (new) | 6 | The investigating agent's case folder for one finding |
| `scripts/clearing/guard.py` (new) | 6 | The path guard (tool name, input, case folder) |
| `scripts/clearing/requests.py` (new) | 6 | The request tool's allow-list server |
| `scripts/clearing/package.py` (new) | 7 | Fix package form, validator, converter to corrections and wrapper entries |
| `scripts/one_fund_build.py` | 8 | Options `--corrections-dir`, `--wrappers-dir` |
| `scripts/clearing/trial.py` (new) | 8 | Baseline, trial, fund rebuild |
| `scripts/clearing/gates.py` (new) | 9, 10 | `GateResult`, `run_gates` (all gates run; one event row each) |
| `scripts/clearing/gates_fix.py` (new) | 9 | F1 to F9, one function each |
| `scripts/clearing/gates_close.py` (new) | 10 | C1 to C6, one function each |
| `scripts/clearing/signature.py` (new) | 11 | The eight questions, one function each |
| `scripts/clearing/scoring.py` (new) | 12 | Judge-test scoring, error file, recompute |
| `scripts/clearing/judge_case.py` (new) | 12 | The judge's case folder (allow-list, order, no-page variant) |
| `pytests/clearing_db.py` (new) | 4 | Builds small baseline/trial databases for the clearing pytests |
| `pytests/test_clearing_*.py` (new) | 4 to 12 | One file per module |
| `ci/run_fixture_build.py`, `ci/README.md` | 4, 5 | Contract step for `facts.py`; event views on the fixture |
| `ci/fixture/runs/b-fixture/events.jsonl` (new), `tests/ci_fixture_expected_clearing_events.sql` (new) | 5 | Fixture event log and its expectation |

Gates are split by outcome into two files (fix gates read two databases and the converter's output; closure gates read one database and the package), each with one function per gate. One file per gate would give fifteen near-empty files sharing the same helpers.

---

### Task 1: Tie-break repair, with a kept reference

**Files:**
- Modify: `macros/check_draft.sql`, `models/intermediate/agent/int_text_proposal_verdict.sql`, `models/intermediate/findings/_check_findings.yml` (one unit test)
- Create: `target/slice7p2_before.duckdb` (copy, git-ignored), `docs/slice7_part2_tiebreak.md`

**Interfaces:**
- Consumes: `scripts/compare_builds.py <left> <right> [--cik C] [--ignore col ...] [--out f.csv]`; `scripts/one_fund_build.py --cik C --work DIR`.
- Produces: `target/slice7p2_before.duckdb`, the reference for this whole plan (Tasks 3, 4 and 13 compare with it).

- [ ] **Step 1: Bring the database up to the branch and keep a copy.** Check no dbt or rebuild process runs (`Get-Process python, dbt -ErrorAction SilentlyContinue`). `target/warehouse.duckdb` was written 2026-12-18 10:38; commit 5cd5e00f (10:47) changed `int_correction_screen`. Run `.\dbt.ps1 build --select int_correction_screen+`. Expected: 0 errors. Then confirm `git log -1 --format=%ci -- models macros seeds tests wrappers corrections dbt_project.yml` is older than the database file, and copy `target/warehouse.duckdb` to `target/slice7p2_before.duckdb`.

- [ ] **Step 2: Show the failure.** Build Apollo alone and compare it with the reference:

`.venv\Scripts\python.exe scripts\one_fund_build.py --cik 0001837532 --work target\scratch\p2_apollo_before`

`.venv\Scripts\python.exe scripts\compare_builds.py target\slice7p2_before.duckdb target\scratch\p2_apollo_before\scratch.duckdb --cik 0001837532 --out target\scratch\p2_apollo_before_compare.csv`

Expected (as `docs/slice7_one_fund_build.md` measured): group C models differ: `int_concept_set_changed_finding`, `int_correction_not_applied_finding`, `int_text_proposal_verdict`, `ledger_finding`, `ledger_state`, `ledger_queue`. Keep the CSV.

- [ ] **Step 3: Add the regression unit test** to `models/intermediate/findings/_check_findings.yml` under `unit_tests:`. It pins that the largest example text wins a tie on the date and row key. It may pass before the change (a tie can fall the same way by chance); Step 2 is the failing evidence.

```yaml
  - name: check_draft_finding_example_tie
    description: >
      Slice 7 Part 2 Task 1. Two detail rows of one finding share report date, accession and context (null): the example is the larger
      text, whatever the row order. FALSE POSITIVE: a later report date still wins over a larger text.
    model: int_concept_set_changed_finding
    given:
      - input: ref('int_concept_set_changed_detail')
        rows:
          - {accession: null, context_id: null, cik: '0000000001', report_date: '2025-03-31', prior_report_date: '2024-12-31', group_id: g, concept_local: B, change: added, concept_positions: 1, concept_fair_value: 1, positions: 1, fair_value: 1, example: 'b example'}
          - {accession: null, context_id: null, cik: '0000000001', report_date: '2025-03-31', prior_report_date: '2024-12-31', group_id: g, concept_local: A, change: added, concept_positions: 1, concept_fair_value: 1, positions: 1, fair_value: 1, example: 'a example'}
          - {accession: null, context_id: null, cik: '0000000001', report_date: '2025-06-30', prior_report_date: '2025-03-31', group_id: h, concept_local: A, change: added, concept_positions: 1, concept_fair_value: 1, positions: 1, fair_value: 1, example: 'a later'}
          - {accession: null, context_id: null, cik: '0000000001', report_date: '2025-03-31', prior_report_date: '2024-12-31', group_id: h, concept_local: Z, change: added, concept_positions: 1, concept_fair_value: 1, positions: 1, fair_value: 1, example: 'z earlier'}
      - input: ref('check_group')
        rows: []
    expect:
      rows:
        - {group_id: g, example: 'b example'}
```

Read `int_concept_set_changed_finding.sql` first: its keys are `report_date` and `group_id`, so group `h` gives two findings (one per date); add the two `h` rows to `expect` with the example of each date (`'a later'` for 2025-06-30, `'z earlier'` for 2025-03-31) and any other column dbt requires.

- [ ] **Step 4: Fix the macro.** In `macros/check_draft.sql`, replace the `example` line with:

```sql
    , max_by(d.example, cast(d.report_date as varchar) || '|' || coalesce(d.accession, '') || '|' || coalesce(d.context_id, '')
             || '|' || coalesce(d.example, '')) as example
```

and add to the header comment: "example: on a tie of date and row the largest example text (slice 7 Part 2: a one-fund build gives the same text as the full build)".

- [ ] **Step 5: Order the lists.** In `int_text_proposal_verdict.sql`, the three lines near line 239:

```sql
        , nullif(string_agg(distinct rv.confirming, ',' order by rv.confirming), '') as confirming
        , nullif(string_agg(distinct rv.contradicting, ',' order by rv.contradicting), '') as contradicting
        , nullif(string_agg(distinct rv.contradicting_small, ',' order by rv.contradicting_small), '') as contradicting_small
```

Search the model for any other `string_agg(` or `list(` without `order by` and order it the same way; list each in the commit body.

- [ ] **Step 6: Build what the change reaches.** `.\dbt.ps1 build --select path:models/intermediate/findings+ int_text_proposal_verdict+`. Expected: 0 errors, the unit test passes.

- [ ] **Step 7: Compare with the reference.** `.venv\Scripts\python.exe scripts\compare_builds.py target\slice7p2_before.duckdb target\warehouse.duckdb --ignore example summary contradicting_small contradicting confirming --out target\scratch\p2_tiebreak_full.csv`. Expected: the 14 stale tables of `docs/slice7_one_fund_build.md` as missing, nothing else. Then run it again without `--ignore` and list, per table, how many rows differ (only those columns may).

**STOP rule:** if any `finding_id`, `seen` or `decision` column, any row count of `ledger_finding`, or any test that holds a pinned count (status or count in `target/run_results.json`) differs from the reference, stop and report to the owner. Do not adjust a pin.

- [ ] **Step 8: Show the repair.** Apollo alone again into `target\scratch\p2_apollo_after`, then compare it with the new full database (`--cik 0001837532`). Expected: only groups A and B of `docs/slice7_one_fund_build.md`; no group C model.

- [ ] **Step 9: Write** `docs/slice7_part2_tiebreak.md` (half a page): the two comparisons (before, after), the rows whose `example` or `summary` changed in the full build, and the STOP check. Regenerate the model map (no model added: expect no change). Commit: `warehouse: tie-break repair for one-fund builds (Part 2 Task 1)`.

---

### Task 2: Ledger carry-overs (judge rules, `removed`) and the spec corrections

**Files:**
- Modify: `seeds/ledger_judge_check.csv`, `seeds/_seeds.yml`, `ledger/record_decision.py`, `ledger/README.md`, `tests/ledger_decision_fields_valid.sql`, `tests/ledger_judge_disposition_kind.sql`, `tests/ledger_judge_check_dates_ordered.sql`, `pytests/test_ledger.py`, `pytests/test_ledger_judge_sql.py`, `scripts/record_build.py`, `pytests/test_build_scripts.py`, `models/ledger/build_test_change.sql`, `models/ledger/_ledger.yml`, `ci/fixture/build_history/20261202T100000.json`, `tests/ci_fixture_expected_build_change.sql`, `docs/2026-12-17-slice-7-spec.md`

**Interfaces:**
- Produces: `record_decision.judge_checks(at, seeds=SEEDS) -> list[tuple[str, str]]` (check, outcome) - was `list[str]`; `validate(decision, kind_list, class_list, judge_list=None)` with `judge_list` of pairs; `build(...)` refuses a judges `fix_recorded` on a kind other than `fix_only` or `disposable_citation`.
- Produces: `record_build.removed(run, previous) -> list[str]`; history file key `removed` (list of test ids); `build_test_change.change` gains `removed`.

- [ ] **Step 1: Failing tests for the judge rules.** Add to `pytests/test_ledger.py` (reuse its helpers for a seeds folder; read the file first and follow its fixture style):

```python
def _judge_seeds(tmp_path, lines):
    seeds = tmp_path / "seeds"
    seeds.mkdir()
    for name in ("ledger_decision_kind.csv", "ledger_disposition_class.csv"):
        (seeds / name).write_text((rd.SEEDS / name).read_text(encoding="utf-8"), encoding="utf-8")
    (seeds / "ledger_judge_check.csv").write_text("check,outcome,switched_on,switched_off,evidence\n" + "".join(lines),
                                                  encoding="utf-8")
    return seeds


def test_judge_switch_is_per_check_and_outcome(tmp_path):
    seeds = _judge_seeds(tmp_path, ["int_rate_bound_finding,close,2026-12-01,,owner 2026-12-01\n"])
    assert rd.judge_checks("2026-12-02", seeds) == [("int_rate_bound_finding", "close")]
    d = {"finding_id": "int_rate_bound_finding:x", "check": "int_rate_bound_finding", "cik": "0000000001", "kind": "fix_recorded",
         "class": None, "fix_ref": "abc", "by": "judges:r1", "at": "2026-12-02", "seen": "s", "evidence": None, "reason": "r"}
    errs = rd.validate(d, rd.kinds(seeds), rd.classes(seeds), rd.judge_checks("2026-12-02", seeds))
    assert "judges are not switched on for this check and outcome" in errs
    d.update(kind="disposition", fix_ref=None, **{"class": "as_filed"}, evidence="page")
    assert rd.validate(d, rd.kinds(seeds), rd.classes(seeds), rd.judge_checks("2026-12-02", seeds)) == []


def test_an_unknown_outcome_in_the_seed_is_refused(tmp_path):
    seeds = _judge_seeds(tmp_path, ["c,maybe,2026-12-01,,e\n"])
    with pytest.raises(ValueError, match="outcome"):
        rd.judge_checks("2026-12-02", seeds)


@pytest.mark.parametrize("kind, allowed", [("fix_only", True), ("disposable_citation", True), ("disposable", False),
                                           ("owner", False), ("to_confirm", False)])
def test_judges_fix_is_limited_by_finding_kind(kind, allowed):
    finding = {"check": "c", "cik": "0000000001", "seen": "s", "kind": kind}
    if allowed:
        assert rd.build("c:x", "fix_recorded", "judges:r1", "r", finding, fix_ref="abc")["kind"] == "fix_recorded"
    else:
        with pytest.raises(ValueError, match="judges may not record a fix"):
            rd.build("c:x", "fix_recorded", "judges:r1", "r", finding, fix_ref="abc")
```

Run `.venv\Scripts\python.exe -m pytest pytests/test_ledger.py -q`. Expected: the three new tests FAIL (`judge_checks` returns strings; no outcome check; `build` does not refuse).

- [ ] **Step 2: Change the seed and the script.** Seed header becomes `check,outcome,switched_on,switched_off,evidence` (no data line: it stays empty). In `_seeds.yml` add column `outcome` (varchar) with `accepted_values: ['fix', 'close']` and make the uniqueness test cover `check || outcome || switched_on`. In `record_decision.py`:

```python
JUDGE_OUTCOME = {"disposition": "close", "fix_recorded": "fix"}
JUDGE_FIX_KINDS = ("fix_only", "disposable_citation")
```

`judge_checks` validates `outcome in ("fix", "close")` (`ValueError("ledger_judge_check: outcome of %s must be fix or close: %r")`) and returns `[(r["check"], r["outcome"]) for r in rows if <in force on at>]`. In `validate`, replace the switch check with:

```python
        pair = (decision.get("check"), JUDGE_OUTCOME.get(kind))
        if pair not in (judge_checks(decision.get("at") or "") if judge_list is None else judge_list):
            errs.append("judges are not switched on for this check and outcome")
```

In `build`, before the disposition rule:

```python
    if by.startswith("judges:") and kind == "fix_recorded" and finding.get("kind") not in JUDGE_FIX_KINDS:
        raise ValueError("nothing recorded: judges may not record a fix on a finding of kind %s" % finding.get("kind"))
```

Update the module docstring paragraph on `judges:` accordingly.

- [ ] **Step 3: The same rules in dbt.** In `tests/ledger_decision_fields_valid.sql` the last `not exists` gains `and j.outcome = case d.kind when 'disposition' then 'close' when 'fix_recorded' then 'fix' end`, and its message says "for this check and outcome". In `tests/ledger_judge_disposition_kind.sql` add:

```sql
union all
select d.decision_id, 'judges recorded a fix on a finding of kind ' || coalesce(a.kind, '(none)') || ': ' || d.finding_id
from {{ ref('stg_ledger_decision') }} d
join {{ ref('ledger_finding') }} f on f.finding_id = d.finding_id
left join {{ ref('ledger_finding_attribute') }} a on a.finding_id = d.finding_id
where d.decided_by like 'judges:%' and d.kind = 'fix_recorded'
  and a.kind is distinct from 'fix_only' and a.kind is distinct from 'disposable_citation'
```

`tests/ledger_judge_check_dates_ordered.sql`: group by `check, outcome` where it groups by `check`. Update `pytests/test_ledger_judge_sql.py` to the new seed header and add one case: a judges `fix_recorded` on a `disposable` finding is flagged. Run the two pytest files (pass), then `.\dbt.ps1 build --select ledger_judge_check ledger_decision_fields_valid ledger_judge_disposition_kind ledger_judge_check_dates_ordered`. Expected: pass. Update `ledger/README.md` (judges section). Commit: `warehouse: judge switches by check and outcome; judges fix limited by kind`.

- [ ] **Step 4: Failing test for `removed`.** Add to `pytests/test_build_scripts.py`:

```python
def test_a_failing_test_that_is_gone_is_removed():
    previous = {"tests": [{"test_id": "test.w.gone", "status": "fail", "count": 2},
                          {"test_id": "test.w.still", "status": "fail", "count": 1}]}
    run = _run(("test.w.still", "fail", 1), ("model.w.m", "success", None))
    assert rb.removed(run, previous) == ["test.w.gone"]
    assert rb.removed(run, None) == []
    assert rb.summary(run, "abc", {}, previous)["removed"] == ["test.w.gone"]
```

Run it. Expected: FAIL (`removed` missing; `summary` takes no `previous`).

- [ ] **Step 5: Implement.** In `record_build.py`:

```python
def removed(run, previous):
    """Kept tests of the previous history file that are not in this run at all (deleted or renamed)."""
    if not previous:
        return []
    ids = {r["unique_id"] for r in run["results"]}
    return sorted(t["test_id"] for t in previous.get("tests", []) if t["test_id"] not in ids)
```

`summary(run, commit, readings, previous=None)` adds `"removed": removed(run, previous)`. `main` reads the newest existing `build_history/*.json` by name before writing the new file and passes it. In `build_test_change.sql`: add `'removed': 'VARCHAR[]'` to the `read_json` columns; carry `removed` of the after build; the change becomes

```sql
    , case when status_after = 'clean' and list_contains(coalesce(removed_after, []), test_id) then 'removed'
           when status_after = 'skipped' then 'not_run' when status_before = 'skipped' then 'run_again'
           when status_before = 'clean' then 'started' when status_after = 'clean' then 'stopped' else 'moved' end as change
```

where `removed_after` is joined from `build` on `built_at`. A file without the key (the 2026-12-17 file) reads null. In `_ledger.yml` add `removed` to the accepted values and the description. Fixture: add `"removed": ["test.warehouse.t2"]` to `ci/fixture/build_history/20261202T100000.json`, and in `tests/ci_fixture_expected_build_change.sql` change t2's expected change from `stopped` to `removed` (and its header line). Run `test_build_scripts.py` (pass) and `.venv\Scripts\python.exe ci\run_fixture_build.py --work %TEMP%\wh_ci_t2` (pass). Commit: `warehouse: build history records removed tests`.

- [ ] **Step 6: Correct the main spec** (`docs/2026-12-17-slice-7-spec.md`) per Part 2 spec section 11, each marked "CORRECTED 2026-12-18 (Part 2)": section 4, a stale new correction fails the full build and is not a ledger finding; section 2 step 2, investigating and fixing are one agent in one session and retries resume it; section 6, the fund rebuild with all accepted fixes before the full build; section 7, the eval has six parts (Part 2 spec section 7) and five runs for all 30; section 12 answer 6, the 25 dollar cap is replaced by "measure first, then the owner sets the cap"; section 13, Part 2 is `2026-12-18-slice-7-part2-spec.md`. Also section 9.1: judges are switched on per check and outcome. Commit: `warehouse: slice 7 spec corrected per Part 2 spec section 11`.

---

### Task 3: Notes items 6 to 9

**Files:**
- Modify: `models/intermediate/corrections/int_correction_screen.sql`, `models/intermediate/corrections/_corrections.yml`, `macros/text_correction_conflict.sql`, `models/intermediate/names/int_correction_name.sql`, `models/intermediate/class/int_correction_class.sql`, `models/intermediate/industry/int_correction_industry.sql`, their `.yml` files, `models/intermediate/industry/int_industry_corrected.sql`, `models/intermediate/compare/cmp_industry.sql`, `tests/int_correction_outcome_listed.sql`, `dbt_project.yml`, `docs/slice7_part1_notes.md`

**Interfaces:**
- Produces: macro `text_correction_conflict(decided, positions)` (second argument new: a relation with `accession, context_id` of the positions after corrections).

The store holds no warehouse correction today, so none of these changes may move a value in the full build. Each item is test-first with a dbt unit test.

- [ ] **Step 1 (item 6): failing unit test.** In `_corrections.yml`, add to the unit test `int_correction_screen_rate_pair` (read it first) a case `j1`/`j2`: `j1` a warehouse `interest_rate` correction whose `int_correction_target` row has `context_id: null`, `key_resolution: not_found` (so the screen gives `rejected|target_not_found`), while its `stg_correction` row has `accession: A, context_id: c-j`; `j2` a warehouse `interest_rate_kind` correction on target `(A, c-j)` that passes the screen. Expected: `j2` `rejected | rate_replacement_incomplete`. Run `.\dbt.ps1 test --select int_correction_screen,test_type:unit`. Expected: FAIL (j2 has a null outcome).

- [ ] **Step 2 (item 6): fix.** In the `target` CTE add `, coalesce(t.context_id, c.context_id) as pair_context_id` and `, c.accession as stored_accession`. In `incomplete_warehouse_rate_pair` group by `coalesce(accession, stored_accession), pair_context_id` (and drop `and context_id is not null`, replace with `and pair_context_id is not null`); join `screened` on the same two expressions. Update the header comment ("Corrections with no target context ... are not grouped" becomes "grouped by the context the store names"). Rerun: PASS. Check the other screen unit tests still pass.

- [ ] **Step 3 (item 7): failing unit test.** On `int_correction_name` (read its existing unit tests in `models/intermediate/names/*.yml` and copy their inputs): two `issuer_name` corrections with different values on a context that `int_row_corrected` does not hold as a position. Expected: both `rejected | target_not_position`, not `conflict`. Add the matching case to the `int_correction_class` and `int_correction_industry` unit tests. Run them. Expected: FAIL.

- [ ] **Step 4 (item 7): fix.** In `macros/text_correction_conflict.sql`:

```sql
{% macro text_correction_conflict(decided, positions) -%}
select d.* replace (
    case when p.accession is null then 'rejected|target_not_position'
         when d.outcome_key is distinct from 'rejected|expected_value_differs' and x.accession is not null then 'rejected|conflict'
         else d.outcome_key end as outcome_key
)
from {{ decided }} d
left join (select distinct accession, context_id from {{ positions }}) p
    on p.accession = d.accession and p.context_id = d.context_id
left join (
    select dd.accession, dd.context_id, dd.field_row
    from {{ decided }} dd
    join (select distinct accession, context_id from {{ positions }}) pp
        on pp.accession = dd.accession and pp.context_id = dd.context_id
    where dd.outcome_key is distinct from 'rejected|expected_value_differs'
    group by dd.accession, dd.context_id, dd.field_row
    having count(distinct dd.conflict_key) > 1
) x on x.accession = d.accession and x.context_id = d.context_id and x.field_row = d.field_row
{%- endmacro %}
```

Each of the three models passes `"(select accession, context_id from " ~ ref('int_row_corrected') ~ " where role = 'position')"`; first read how `int_correction_application` decides `target_not_position` and use exactly that condition, so the two models agree. Update the macro's header. Rerun the unit tests: PASS.

- [ ] **Step 5 (item 8): failing unit test** on `int_industry_corrected`: one position with one industry correction whose `outcome_key` is `rejected|conflict`. Expected `correction_outcome: rejected`. On `cmp_industry`: that position with a production value equal to the correction's value; expected cause not `correction`. FAIL first.

- [ ] **Step 6 (item 8): fix.** In `int_industry_corrected.correction_outcome` add `when split_part(c.outcome_key, '|', 1) = 'rejected' then 'rejected'`; in `cmp_industry` the `t_correction` condition gains `and correction_outcome is distinct from 'rejected'` (read how `cmp_industry` reads it; add the column to its input CTE if needed). Add `rejected` to the accepted values of `correction_outcome` in the yml. PASS.

- [ ] **Step 7 (item 9): named ceiling.** Add `('rejected', 'b2_rate_replacement_incomplete')` to `tests/int_correction_outcome_listed.sql` with a header line, `"rejected|b2_rate_replacement_incomplete": 0` to `correction_outcome_max` in `dbt_project.yml` (comment: "Part 2 Task 3, notes item 9: named, ceiling 0 (a tightening)"), and to `_corrections.yml` a `baseline_correction_count` entry with `key: "rejected|b2_rate_replacement_incomplete"` and `name: baseline_int_correction_rejected_b2_rate_replacement_incomplete`. Read `pin_reason` in `dbt_project.yml` and add a reason for the new test name in the form the others use.

- [ ] **Step 8: Build and compare.** `.\dbt.ps1 build --select int_correction_screen+ int_correction_name+ int_correction_class+ int_correction_industry+`. Expected: 0 errors. `compare_builds.py target\slice7p2_before.duckdb target\warehouse.duckdb --ignore example summary contradicting_small contradicting confirming`: no model differs beyond Task 1's list. **STOP rule:** any differing value or finding id: stop and report.

- [ ] **Step 9:** In `docs/slice7_part1_notes.md` mark items 1 to 9 of "For Part 2" as done with the commit. Commit: `warehouse: Part 1 notes items 6 to 9`.

---

### Task 4: The facts the gates read (rows of a finding, value before, `facts.py`)

**Files:**
- Create: `models/intermediate/findings/int_finding_row_older.sql`, `models/ledger/ledger_finding_row.sql`, `macros/value_before_text.sql`, `models/intermediate/corrections/int_position_value_before.sql`, `tests/ledger_finding_row_matches_size.sql`, `tests/int_position_value_before_equals_correction.sql`, `scripts/clearing/__init__.py`, `scripts/clearing/facts.py`, `scripts/clearing/settings.json`, `scripts/clearing/settings.py`, `pytests/clearing_db.py`, `pytests/test_clearing_facts.py`
- Modify: `macros/check_draft.sql`, `models/intermediate/findings/int_finding_size_older.sql`, `models/intermediate/corrections/int_correction_value_before.sql`, the `.yml` files of every model `facts.py` names (`config.meta.outside_readers: [scripts/clearing/facts.py]`), `ci/run_fixture_build.py`, `ci/README.md`, `docs/MODEL_MAP.md`

**Gaps this task fills.** The warehouse has no model listing the rows of a ledger finding (the row lists exist only inside `int_finding_size_older` and the detail models), and no model stating the value before for a published field that no correction targets yet (`int_correction_value_before` covers correction targets only).

**Interfaces:**
- Produces: macro `check_draft_finding_id(check, alias)`: the id expression of `check_draft_finding`, text unchanged.
- Produces: `ledger_finding_row(finding_id, "check", cik, accession, context_id, report_date)`, one row per finding and position row; findings with no position rows have no row.
- Produces: `int_position_value_before(accession, context_id, cik, report_date, correction_field, value_before)`: one row per published position and per `correction_field` of seed `correction_field` whose `store_pattern` admits `warehouse` and whose step is `filed`, `converted`, `reading_input` or `companion`.
- Produces in `scripts/clearing/facts.py` (every function takes a read-only connection `con` or two database paths; returns plain Python):
  - `open_db(path) -> duckdb.DuckDBPyConnection` (read-only)
  - `finding(con, finding_id) -> dict | None`: keys `finding_id, check, cik, report_date, summary, seen, field, reason_or_group, kind`
  - `finding_ids(con, cik) -> set[str]`
  - `finding_rows(con, finding_id) -> list[dict]`: `accession, context_id, report_date`, sorted
  - `observation_rows(con, cik, keys) -> list[dict]`: `int_observation` rows for the (accession, context_id) keys
  - `changed_fields(base_db, trial_db, cik) -> list[dict]`: `accession, context_id, report_date, field, before, after` (each a dict of `value, value_num, value_date, status`), every (row, field) of `int_observation_field` whose value, number, date or status differs, a row present on one side only included
  - `published_keys(con, cik) -> set[tuple]` and `published_fair_value(con, cik) -> dict[str, float]` (report date text to sum) from `wh_fact_observation`
  - `field_averages(con, cik, field) -> dict[str, float]`: report date to `avg(value_num)` over `int_observation_field`
  - `tied_blocks(con, cik) -> set[tuple]`: `(accession, schedule_seq, row_index, block_key)` of `int_block_check` with `status = 'ties'`
  - `row_page(con, accession, context_id) -> dict`: `table_index, row_index, cells (list[str]), headings (list[dict(row_index, text)]), footnotes (list[dict(footnote_key, label, text)])`
  - `row_tags(con, accession, context_id) -> list[dict]`: `concept, value_text, value_numeric, unit_id, decimals, displayed_text, scale`
  - `field_read(con, accession, context_id) -> dict[str, dict]`: field to `value_filed, printed_text, unit, decimals`
  - `value_before(con, accession, context_id) -> dict[str, str]`: correction_field to value_before
  - `location_text(con, accession, where, index) -> str | None` (`where` in `row`, `footnote`, `text_block`)
  - `finding_locations(con, finding_id) -> set[tuple]`: `(accession, where, index)` of the printed rows, headings and linked footnotes of the finding's rows
  - `unsure_rules(con, rule_ids) -> set[str]`
  - `check_schema(db_path) -> list[str]`: runs every query with arguments that match nothing; returns errors
- Produces: `settings.load(path=None) -> dict` with defaults from `settings.json`.

- [ ] **Step 1: Failing dbt tests for the two models.** `tests/ledger_finding_row_matches_size.sql`:

```sql
-- Slice 7 Part 2 Task 4: THIS TEST IS STRUCTURAL. Every row of ledger_finding_row names a finding of ledger_finding, and for every
-- finding sized on its rows (ledger_finding_size.size_basis 'rows') the distinct positions listed equal the size's positions.
-- Ceiling 0, error.
select r.finding_id, 'row of a finding that is not produced' as problem
from {{ ref('ledger_finding_row') }} r
anti join {{ ref('ledger_finding') }} f on f.finding_id = r.finding_id
union all
select s.finding_id, 'positions ' || coalesce(cast(n.positions as varchar), '0') || ' listed, ' || cast(s.positions as varchar) || ' sized'
from {{ ref('ledger_finding_size') }} s
left join (select finding_id, count(distinct accession || '|' || context_id) as positions
           from {{ ref('ledger_finding_row') }} group by 1) n on n.finding_id = s.finding_id
where s.size_basis = 'rows' and s.positions is not null and coalesce(n.positions, 0) <> s.positions
```

`tests/int_position_value_before_equals_correction.sql`: one row per correction target of `int_correction_value_before` whose `value_before` differs (`is distinct from`) from `int_position_value_before` on the same (accession, context_id) and the correction's field (join `int_correction_target` for `field`), for targets that are published positions (`int_row_corrected.is_published`). Ceiling 0, error. Run `.\dbt.ps1 build --select ledger_finding_row_matches_size int_position_value_before_equals_correction`: FAIL (models missing).

- [ ] **Step 2: The id macro.** In `macros/check_draft.sql` add

```sql
{% macro check_draft_finding_id(check, alias) -%}
{%- set keys = check_draft_entry(check)['keys'] -%}
left(md5('{{ check }}|' || {{ alias }}.cik{% for k in keys %} || '|' || coalesce(cast({{ alias }}.{{ k }} as varchar), ''){% endfor %}), 16)
{%- endmacro %}
```

and use `{{ check_draft_finding_id(check, 'd') }} as finding_id` in `check_draft_finding` (the compiled SQL must be character for character what it was: compare `target/compiled/.../int_rate_bound_finding.sql` before and after).

- [ ] **Step 3: Move the older row lists.** Create `int_finding_row_older.sql` with the CTEs `obs` (not needed: drop), `tr_rows` through `rc_rows` and `position_rows` of `int_finding_size_older.sql` moved verbatim, ending `select "check", finding_id, accession, context_id, report_date from position_rows`. In `int_finding_size_older.sql` replace those CTEs with `position_rows as (select * from {{ ref('int_finding_row_older') }})`. Kind `finding_detail`, yml entry with description in `_check_findings.yml`'s style.

- [ ] **Step 4: Write `ledger_finding_row.sql`:**

```sql
-- Slice 7 Part 2 Task 4: the position rows of every ledger finding, one row per (finding_id, accession, context_id). The case folder, the
-- closure gates and the signature test read it (scripts/clearing/facts.py). A finding with no position rows (a block layout, a printed
-- total row, a fund-level concept change, a side observation) has no row here. Rows are restated from the same detail models and keys as
-- the finding models, so a row can only belong to a finding that exists (tests/ledger_finding_row_matches_size.sql).
with draft as (
{%- for e in check_draft_sources() %}
    {{ '' if loop.first else 'union all' }}
    select 'int_{{ e.check }}_finding:' || {{ check_draft_finding_id(e.check, 'd') }} as finding_id, 'int_{{ e.check }}_finding' as "check",
        d.cik, d.accession, d.context_id, d.report_date
    from {{ ref('int_' ~ e.check ~ '_detail') }} d
    where d.context_id is not null
{%- endfor %}
)

, reason as (
    select 'int_unresolved_value_finding:' || left(md5('unresolved_value|' || cik || '|' || field || '|' || reason_id), 16),
        'int_unresolved_value_finding', cik, accession, context_id, report_date
    from {{ ref('int_unresolved_value_detail') }}
    union all
    select 'int_owner_rule_pending_finding:' || left(md5('owner_rule_pending|' || cik || '|' || rule_key), 16),
        'int_owner_rule_pending_finding', cik, accession, context_id, report_date
    from {{ ref('int_owner_rule_pending_detail') }}
    union all
    select 'int_absent_rate_finding:' || left(md5('absent_rate|' || cik || '|' || field || '|' || group_id), 16),
        'int_absent_rate_finding', cik, accession, context_id, report_date
    from {{ ref('int_absent_rate_detail') }}
)

, older as (
    select o."check" || ':' || o.finding_id, o."check", s.cik, o.accession, o.context_id, o.report_date
    from {{ ref('int_finding_row_older') }} o
    join {{ ref('int_source_row') }} s on s.accession = o.accession and s.context_id = o.context_id
)

, block as (
    select 'int_block_finding:' || f.finding_id, 'int_block_finding', f.cik, m.accession, m.member_context_id, m.report_date
    from {{ ref('int_block_finding') }} f
    join {{ ref('int_block_member') }} m
        on m.cik = f.cik and m.report_date = f.report_date and m.schedule_seq = f.schedule_seq and m.block_key = f.block_key
       and list_contains(f.accessions, m.accession)
    where f.finding_kind <> 'layout_not_described' and m.member_context_id is not null and m.is_published
)

select distinct * from (
    select * from draft union all select * from reason union all select * from older union all select * from block
) t(finding_id, "check", cik, accession, context_id, report_date)
```

Before writing it, read the three S5 finding models and confirm the id expressions are exactly those shown (copy them from the model files, not from this plan). Read `int_block_finding.sql` for how a non-layout finding names its block; if `accessions`, `schedule_seq` and `block_key` do not identify one block, say so in the commit and drop the `block` CTE (block findings then have no rows: decision 5). Yml entry in `_ledger.yml`, meta `outside_readers: [scripts/clearing/facts.py]`.

- [ ] **Step 5: The value before for every published field.** Move the `case ... end` that computes `value_before` in `int_correction_value_before.sql` into `macros/value_before_text.sql` as `value_before_text(layer_field, n)` (arguments: the SQL of the layer field and the alias of the base row), used by both models. `int_position_value_before` crosses `int_row_corrected` (`is_published`) with the `correction_field` rows described in the interface, joins the same `base` (copy its CTE; `int_correction_value_before_read` covers non-filed contexts) and selects `value_before_text(...)`. Kind `agent` (it feeds no published value; it is material for the case folder). Build: `.\dbt.ps1 build --select int_correction_value_before+ int_position_value_before int_finding_row_older+ ledger_finding_row ledger_finding_row_matches_size int_position_value_before_equals_correction`. Expected: pass. Compare with the reference: `int_correction_value_before` and `ledger_finding_size` must be identical (STOP if not).

- [ ] **Step 6: Count findings without rows** (point for the owner 3): `select count(*) from ledger_finding f anti join ledger_finding_row r using (finding_id) where f.cik in (...)` by check, written into the commit body and later into the account.

- [ ] **Step 7: Failing pytest for `facts.py`.** Write `pytests/clearing_db.py`, a helper that creates a DuckDB file with exactly the tables and columns `facts.py` reads, from Python lists:

```python
"""Small build databases for the clearing pytests. Each table has only the columns scripts/clearing/facts.py reads; the CI
fixture build checks those columns against the real models (facts.check_schema)."""
import duckdb

TABLES = {
    "ledger_finding": "finding_id varchar, \"check\" varchar, cik varchar, report_date date, summary varchar, seen varchar",
    "ledger_finding_attribute": "finding_id varchar, \"check\" varchar, field varchar, reason_or_group varchar, kind varchar",
    "ledger_finding_row": "finding_id varchar, \"check\" varchar, cik varchar, accession varchar, context_id varchar, report_date date",
    "int_observation_field": "accession varchar, context_id varchar, cik varchar, report_date date, field varchar, value varchar, "
                             "value_num double, value_date date, status varchar, reason varchar, rule_id varchar, correction_id varchar",
    "int_observation": "accession varchar, context_id varchar, cik varchar, report_date date, fair_value double, issuer varchar",
    "wh_fact_observation": "accession_number varchar, src_context_id varchar, cik varchar, report_date date, fair_value double",
    "int_block_check": "accession varchar, cik varchar, report_date date, schedule_seq integer, row_index integer, block_key varchar, "
                       "status varchar",
    "int_page_position": "accession varchar, context_id varchar, table_index integer, row_index integer",
    "stg_filed_document_row": "accession varchar, row_index integer, table_index integer, cells varchar[]",
    "int_position_heading": "accession varchar, context_id varchar, heading_row_index integer, text varchar",
    "int_position_footnote": "accession varchar, context_id varchar, footnote_key varchar",
    "int_footnote_printed": "accession varchar, footnote_key varchar, label varchar, text varchar",
    "stg_filed_text_block": "accession varchar, block_index integer, text varchar",
    "stg_filed_fact": "accession varchar, fact_id varchar, concept varchar, context_id varchar, unit_id varchar, value_text varchar, "
                      "value_numeric double, decimals varchar",
    "stg_filed_fact_placement": "accession varchar, fact_id varchar, displayed_text varchar, scale integer",
    "int_field_read": "accession varchar, context_id varchar, field varchar, value_filed varchar, printed_text varchar, unit varchar, "
                      "decimals varchar",
    "int_position_value_before": "accession varchar, context_id varchar, correction_field varchar, value_before varchar",
    "class_value_rule": "rule_key varchar, basis varchar",
    "int_class_text_rule": "rule_id varchar, unsure_other varchar",
}


def make(path, **rows):
    """A database at path with every table of TABLES; rows[name] is a list of tuples in the column order above."""
    con = duckdb.connect(str(path))
    for name, columns in TABLES.items():
        con.execute(f'create table "{name}" ({columns})')
        if rows.get(name):
            marks = ", ".join("?" for _ in columns.split(", "))
            con.executemany(f'insert into "{name}" values ({marks})', rows[name])
    con.close()
    return path
```

Read the real column types (`stg_filed_document_row.cells`, `stg_filed_fact.decimals`, `int_page_position.row_index`) with the scratchpad column script before fixing these types. `pytests/test_clearing_facts.py`:

```python
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import facts  # noqa: E402
import clearing_db  # noqa: E402

F = "int_rate_bound_finding:aaaa"


def _base(path, value="5.0"):
    return clearing_db.make(
        path,
        ledger_finding=[(F, "int_rate_bound_finding", "0000000001", None, "s", "seen")],
        ledger_finding_attribute=[(F, "int_rate_bound_finding", "spread", "g", "disposable_citation")],
        ledger_finding_row=[(F, "int_rate_bound_finding", "0000000001", "A", "c-1", "2026-03-31")],
        int_observation_field=[("A", "c-1", "0000000001", "2026-03-31", "spread", value, float(value), None, "normalised",
                                None, None, None)],
        int_page_position=[("A", "c-1", 3, 40)],
        stg_filed_document_row=[("A", 40, 3, ["Acme Corp", "First lien", "S+450", "1,000"])],
        int_position_footnote=[("A", "c-1", "A|7")],
        int_footnote_printed=[("A", "A|7", "(7)", "Non-accrual")],
    )


def test_finding_rows_and_attributes(tmp_path):
    con = facts.open_db(_base(tmp_path / "b.duckdb"))
    assert facts.finding(con, F)["kind"] == "disposable_citation"
    assert facts.finding_rows(con, F) == [{"accession": "A", "context_id": "c-1", "report_date": "2026-03-31"}]
    assert facts.finding(con, "nope:x") is None


def test_changed_fields_sees_a_new_value(tmp_path):
    base, trial = _base(tmp_path / "b.duckdb"), _base(tmp_path / "t.duckdb", value="4.5")
    (row,) = facts.changed_fields(base, trial, "0000000001")
    assert (row["field"], row["before"]["value"], row["after"]["value"]) == ("spread", "5.0", "4.5")
    assert facts.changed_fields(base, base, "0000000001") == []


def test_row_page_and_location_text(tmp_path):
    con = facts.open_db(_base(tmp_path / "b.duckdb"))
    page = facts.row_page(con, "A", "c-1")
    assert page["cells"] == ["Acme Corp", "First lien", "S+450", "1,000"]
    assert page["footnotes"] == [{"footnote_key": "A|7", "label": "(7)", "text": "Non-accrual"}]
    assert facts.location_text(con, "A", "row", "40") == "Acme Corp | First lien | S+450 | 1,000"
    assert facts.location_text(con, "A", "footnote", "A|7") == "Non-accrual"
    assert ("A", "row", "40") in facts.finding_locations(con, F)
    assert ("A", "footnote", "A|7") in facts.finding_locations(con, F)


def test_check_schema_finds_a_missing_column(tmp_path):
    path = _base(tmp_path / "b.duckdb")
    assert facts.check_schema(path) == []
    import duckdb
    con = duckdb.connect(str(path))
    con.execute("alter table int_block_check drop column status")
    con.close()
    assert any("int_block_check" in e for e in facts.check_schema(path))
```

Run `.venv\Scripts\python.exe -m pytest pytests/test_clearing_facts.py -q`. Expected: FAIL, `No module named 'clearing'`.

- [ ] **Step 8: Write `scripts/clearing/__init__.py`** (`WAREHOUSE = Path(__file__).resolve().parents[2]`), `settings.json`:

```json
{
 "signature_fair_value_share": 0.05,
 "f7_size_factor": 10,
 "c3_read_all_up_to": 20,
 "c3_largest": 10,
 "c3_random": 10,
 "max_retries": 2,
 "fund_value_tolerance": 0.005,
 "unsure_rulings": []
}
```

`settings.py` (`load(path=None)`: reads the file, refuses unknown keys or a missing key with `ValueError`), and `facts.py`. Every query is a module-level constant named `Q_<NAME>` so `check_schema` can run them all; `changed_fields` attaches both files read-only (as `compare_builds.compare` does) and uses

```sql
select coalesce(b.accession, t.accession) as accession, coalesce(b.context_id, t.context_id) as context_id,
       cast(coalesce(b.report_date, t.report_date) as varchar) as report_date, coalesce(b.field, t.field) as field,
       b.value as b_value, b.value_num as b_num, cast(b.value_date as varchar) as b_date, b.status as b_status,
       t.value as t_value, t.value_num as t_num, cast(t.value_date as varchar) as t_date, t.status as t_status
from (select * from b.main.int_observation_field where cik = ?) b
full join (select * from t.main.int_observation_field where cik = ?) t
  on t.accession = b.accession and t.context_id = b.context_id and t.field = b.field
where b.value is distinct from t.value or b.value_num is distinct from t.value_num
   or b.value_date is distinct from t.value_date or b.status is distinct from t.status
order by 1, 2, 4
```

Dates are returned as `YYYY-MM-DD` text everywhere (AGENTS.md: a timestamp cast to text has broken id inputs three times). `location_text` joins `cells` with `" | "`; `index` is text and cast inside the query. `check_schema` calls every `Q_*` with `'~none~'` for text parameters and `-1` for numbers and collects exceptions as `"<query name>: <error>"`. Run the tests: PASS.

- [ ] **Step 9: The contract step in CI.** In `ci/run_fixture_build.py`, after the last dbt step, add step "(f) clearing facts": import `scripts/clearing/facts.py` (add `WAREHOUSE / "scripts"` to `sys.path`) and exit 1 when `facts.check_schema(work / "ci.duckdb")` returns errors, printing each. Add `"path:models/ledger"` is already selected; add `path:models/intermediate/corrections/int_position_value_before.sql` only if `path:models/intermediate/*/int_*.sql` does not already cover it (it does: confirm). Document the step in `ci/README.md` ("What it does"). Run the fixture build: PASS.

- [ ] **Step 10:** Declare `scripts/clearing/facts.py` in `config.meta.outside_readers` of every model it names, regenerate the model map, run `pytests/test_model_map.py` (pass). Commit: `warehouse: rows of a finding, value before per field, clearing facts module`.

---

### Task 5: Event log and run record layout

**Files:**
- Create: `scripts/clearing/events.py`, `scripts/clearing/runs.py`, `models/ledger/clearing_event.sql`, `models/ledger/clearing_event_segment_summary.sql`, `models/ledger/clearing_event_finding_summary.sql`, `ci/fixture/runs/b-fixture/events.jsonl`, `tests/ci_fixture_expected_clearing_events.sql`, `pytests/test_clearing_events.py`
- Modify: `dbt_project.yml` (vars `clearing_events_dir: "runs"`, `clearing_events_enabled: false`), `models/ledger/_ledger.yml`, `ci/run_fixture_build.py`, `ci/README.md`, `.gitignore` (nothing: `runs/` is committed with a batch, Part 3), `docs/MODEL_MAP.md`

**Interfaces:**
- Produces `scripts/clearing/runs.py`:
  - `RUNS = WAREHOUSE / "runs"`; `finding_dir_name(finding_id) -> str` (`check:id` to `check__id`; refuses any other character than `[A-Za-z0-9_.-:]`)
  - `batch_dir(batch_id, root=RUNS) -> Path`; `attempt_dir(batch_id, finding_id, attempt, root=RUNS) -> Path` (`<batch>/<finding>/attempt_<n>`)
  - `scratch_dir(batch_id, cik, kind, finding_id=None, attempt=None) -> Path` under `target/scratch/<batch_id>/<cik>/` with kind `baseline`, `trial/<finding>/attempt_<n>` or `rebuild`
- Produces `scripts/clearing/events.py`:
  - `SEGMENTS = ("pick", "baseline_build", "investigate", "trial_build", "gate", "signature", "judge", "route", "fund_rebuild", "full_build")`
  - `ERROR_CLASSES = ("timeout", "usage_limit", "unreadable_answer", "model_mismatch", "build_failed", "exception")`
  - `FIELDS`: `event_id, batch_id, cik, finding_id, attempt, segment, name, started_at, ended_at, seconds_working, seconds_waiting, outcome, error_class, error_detail, gen_ai.provider.name, gen_ai.request.model, gen_ai.response.model, gen_ai.usage.input_tokens, gen_ai.usage.output_tokens, usage.cache_read_input_tokens, usage.cache_creation_input_tokens, cost_usd, prompt_sha256, code_commit`
  - `write_event(batch_dir, **fields) -> dict` (validates, fills `event_id`, appends one ASCII JSON line to `<batch_dir>/events.jsonl` under a lock file; returns the line)
  - `segment(batch_dir, *, batch_id, segment, name=None, cik=None, finding_id=None, attempt=None, code_commit=None)`: context manager yielding a dict the caller fills (`outcome`, `seconds_waiting`, tokens, model names, `cost_usd`, `prompt_sha256`); writes on exit; on an exception writes `outcome "error"` and `error_class` (the exception's `error_class` attribute, else `exception`) and re-raises
  - `read_events(batch_dir) -> list[dict]`; `missing(events, expected) -> list[tuple]` where `expected` is a list of `(segment, name, finding_id, attempt)`
  - `class ClearingError(Exception)` with attribute `error_class`

Rules: `outcome` is required and is one of `pass`, `fail`, `not_applicable`, `ok`, `error`, or a free word for route segments (`owner`, `accepted`, `retry`, `stronger_model`); `error_class` is set if and only if `outcome` is `error`. Times are UTC ISO text with `Z`. `seconds_working = ended - started - seconds_waiting`, never negative. Token and dollar fields are null unless the caller sets them from an API's own usage figures; the writer never estimates. `event_id` is the first 16 hex characters of sha256 of the line's other fields as sorted JSON.

- [ ] **Step 1: Failing tests** `pytests/test_clearing_events.py`:

```python
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import events, runs  # noqa: E402


def test_one_line_per_event_with_working_and_waiting_time_apart(tmp_path):
    with events.segment(tmp_path, batch_id="b1", segment="gate", name="F3", cik="0000000001", finding_id="c:x",
                        attempt=1) as ev:
        ev["outcome"] = "pass"
        ev["seconds_waiting"] = 0.0
    (line,) = events.read_events(tmp_path)
    assert line["segment"] == "gate" and line["name"] == "F3" and line["outcome"] == "pass"
    assert line["seconds_working"] >= 0 and line["error_class"] is None
    assert line["gen_ai.usage.input_tokens"] is None and line["cost_usd"] is None
    assert (tmp_path / "events.jsonl").read_text(encoding="ascii").count("\n") == 1


def test_an_exception_is_an_error_row_with_its_class_and_is_raised(tmp_path):
    with pytest.raises(events.ClearingError):
        with events.segment(tmp_path, batch_id="b1", segment="trial_build", cik="0000000001", finding_id="c:x", attempt=1):
            raise events.ClearingError("build_failed", "run exit 2")
    (line,) = events.read_events(tmp_path)
    assert (line["outcome"], line["error_class"]) == ("error", "build_failed")


def test_bad_rows_are_refused(tmp_path):
    with pytest.raises(ValueError, match="segment"):
        events.write_event(tmp_path, batch_id="b1", segment="nap", outcome="ok", started_at="2026-12-18T10:00:00Z",
                           ended_at="2026-12-18T10:00:01Z")
    with pytest.raises(ValueError, match="error_class"):
        events.write_event(tmp_path, batch_id="b1", segment="gate", outcome="fail", error_class="timeout",
                           started_at="2026-12-18T10:00:00Z", ended_at="2026-12-18T10:00:01Z")
    with pytest.raises(ValueError, match="unknown"):
        events.write_event(tmp_path, batch_id="b1", segment="gate", outcome="ok", tokens=5,
                           started_at="2026-12-18T10:00:00Z", ended_at="2026-12-18T10:00:01Z")


def test_missing_lists_the_segments_without_a_row(tmp_path):
    events.write_event(tmp_path, batch_id="b1", segment="gate", name="F1", finding_id="c:x", attempt=1, outcome="pass",
                       started_at="2026-12-18T10:00:00Z", ended_at="2026-12-18T10:00:01Z")
    rows = events.read_events(tmp_path)
    assert events.missing(rows, [("gate", "F1", "c:x", 1), ("gate", "F2", "c:x", 1)]) == [("gate", "F2", "c:x", 1)]


def test_finding_folder_names_have_no_colon():
    assert runs.finding_dir_name("int_rate_bound_finding:ab12") == "int_rate_bound_finding__ab12"
    with pytest.raises(ValueError):
        runs.finding_dir_name("x:../y")
```

Run: FAIL (`No module named 'clearing.events'`).

- [ ] **Step 2: Implement `runs.py` and `events.py`** to the interface above (lock file `events.jsonl.lock`, created with `os.O_CREAT | os.O_EXCL`, as `ledger/record_decision.py` does; `json.dumps(line, sort_keys=True, ensure_ascii=True)`). Run the tests: PASS.

- [ ] **Step 3: Fixture and its expectation, then the views.** Write `ci/fixture/runs/b-fixture/events.jsonl` with 8 lines written by `events.write_event` from a short script run once (keep the script out of the repository; paste its output): finding `c:f1` attempt 1: `baseline_build ok` (600 s), `trial_build ok` (700 s), `gate F1 pass`, `gate F3 fail`, `signature ok`; attempt 2: `trial_build error usage_limit` (300 s working, 120 s waiting); finding `c:f2` attempt 1: `gate C1 pass`, `judge anthropic ok` with input 1000, output 200 tokens and `cost_usd` 0.05. Write `tests/ci_fixture_expected_clearing_events.sql` (enabled by var `ci_fixture`, body under `{% if var('clearing_events_enabled', false) %}` as `ci_fixture_expected_build_change.sql` does) expecting exactly: `clearing_event` 8 rows; `clearing_event_segment_summary` for `trial_build`: count 2, failure_rate 0.5, seconds_waiting 120; `clearing_event_finding_summary` for `c:f1`: attempts 2, last segment `trial_build`, last outcome `error`; for `c:f2`: cost_usd 0.05. Add the test path to `BUILD_SELECT` and vars `clearing_events_enabled: True`, `clearing_events_dir: (FIXTURE / "runs").as_posix()` to `ci/run_fixture_build.py`. Run the fixture build: FAIL (views missing).

- [ ] **Step 4: Write the three views** in `models/ledger/` (`config(materialized='view', enabled=var('clearing_events_enabled', false))`):

```sql
-- clearing_event.sql: the event log of the clearing loop (slice 7 Part 2 spec 3.2), one row per segment per attempt, read from the
-- files scripts/clearing/events.py writes (one per batch: <clearing_events_dir>/<batch>/events.jsonl). A VIEW: it shows a batch's rows
-- as soon as they are written. Field names in the file follow OpenTelemetry GenAI where one exists; here they are snake_case.
select
    event_id, batch_id, cik, finding_id, attempt, segment, name
    , cast(started_at as timestamp) as started_at, cast(ended_at as timestamp) as ended_at
    , seconds_working, seconds_waiting, outcome, error_class, error_detail
    , "gen_ai.provider.name" as provider, "gen_ai.request.model" as model_requested, "gen_ai.response.model" as model_served
    , "gen_ai.usage.input_tokens" as input_tokens, "gen_ai.usage.output_tokens" as output_tokens
    , "usage.cache_read_input_tokens" as cache_read_tokens, "usage.cache_creation_input_tokens" as cache_write_tokens
    , cost_usd, prompt_sha256, code_commit
from read_json('{{ var("clearing_events_dir") }}/*/events.jsonl', format='newline_delimited', columns={
    'event_id': 'VARCHAR', 'batch_id': 'VARCHAR', 'cik': 'VARCHAR', 'finding_id': 'VARCHAR', 'attempt': 'INTEGER',
    'segment': 'VARCHAR', 'name': 'VARCHAR', 'started_at': 'VARCHAR', 'ended_at': 'VARCHAR', 'seconds_working': 'DOUBLE',
    'seconds_waiting': 'DOUBLE', 'outcome': 'VARCHAR', 'error_class': 'VARCHAR', 'error_detail': 'VARCHAR',
    'gen_ai.provider.name': 'VARCHAR', 'gen_ai.request.model': 'VARCHAR', 'gen_ai.response.model': 'VARCHAR',
    'gen_ai.usage.input_tokens': 'BIGINT', 'gen_ai.usage.output_tokens': 'BIGINT', 'usage.cache_read_input_tokens': 'BIGINT',
    'usage.cache_creation_input_tokens': 'BIGINT', 'cost_usd': 'DOUBLE', 'prompt_sha256': 'VARCHAR', 'code_commit': 'VARCHAR'})
```

`clearing_event_segment_summary`: group by `segment, name`: `count(*) as events`, `sum(seconds_working)`, `avg(seconds_working)`, `sum(seconds_waiting)`, `sum(cost_usd)`, the four token sums, `avg(case when outcome in ('fail', 'error') then 1.0 else 0.0 end) as failure_rate`, `count(*) filter (where outcome = 'error') as errors`. `clearing_event_finding_summary`: group by `batch_id, finding_id` (finding not null): total working and waiting seconds, `sum(cost_usd)`, `max(attempt) as attempts`, `max_by(segment, ended_at) as last_segment`, `max_by(outcome, ended_at) as last_outcome`. Yml entries in `_ledger.yml` (description: off until a batch has written a file; the CI fixture turns them on; read by no model; not a ledger finding source). Run the fixture build: PASS. Run `.\dbt.ps1 parse` in the project (views stay disabled). Regenerate the model map.

- [ ] **Step 5:** Commit: `warehouse: clearing event log, run record paths, event views`.

---

### Task 6: Case folder, path guard and request server

**Files:**
- Create: `scripts/clearing/case_folder.py`, `scripts/clearing/guard.py`, `scripts/clearing/requests.py`, `pytests/test_clearing_case_folder.py`, `pytests/test_clearing_guard.py`

**Interfaces:**
- Consumes: `facts.*` (Task 4), `settings.load()`.
- Produces `case_folder.build(baseline_db, finding_id, out_dir, *, batch_id, settings) -> Path`. Writes into `out_dir` (must not exist; must be outside the repository: refuse a path inside `WAREHOUSE.parent`):
  - `finding.json`: `finding_id, check, cik, report_date, summary, field, reason_or_group, kind`
  - `rows.csv`: one line per finding row: `accession, context_id, report_date` and every column of `int_observation` for it
  - `value_before.csv`: `accession, context_id, field, value_before` (field = correction_field name, the name the package uses)
  - `page.json`: per row, `facts.row_page`
  - `tags.json`: per row, `facts.row_tags` and `facts.field_read`
  - `rows_to_read.csv`: C3's draw (all rows when at most `c3_read_all_up_to`; else the `c3_largest` largest by fair value at the latest date and `c3_random` drawn with `random.Random(int(sha256(batch_id|finding_id)[:16], 16))` from the rest, sorted)
  - `form.json`: the empty fix package (Task 7's `package.template(finding_id)`)
  - `README.txt`: one paragraph: what each file is, and that `request` is the only way to more material
  Nothing else: no notes, no earlier attempt, no gate output, no test answer.
- Produces `guard.check(tool_name: str, tool_input: dict, case_dir: Path, cwd: Path) -> str | None`: `None` allows; a text refuses. Allowed: `Read` (`file_path`), `Grep` and `Glob` (`path`, default `cwd`; and `pattern` for Glob) resolving inside `case_dir`; `Write` and `Edit` only to `case_dir / "package.json"`. Everything else refused, `Bash` and `PowerShell` by name. Resolution: `Path(cwd, p)`, then `os.path.realpath` (follows links and junctions); refused when the result is not inside `realpath(case_dir)`; a Glob pattern containing `..` or starting with a drive or `/` is refused.
- Produces `requests.serve(request: dict, *, cik, accessions_allowed: set[str], baseline_db, filed_dir, served_dir) -> dict`: kinds `filing_rows` (`accession`, `row_from`, `row_to`, at most 200 rows: `stg_filed_document_row` cells read from `filed_dir/cik=<cik>/accession=<a>/document_row.parquet`), `filing_text` (`accession`, `contains`: the text blocks and footnotes holding that text, at most 20), `fund_rows` (`report_date`, optional `issuer_contains`: the fund's `int_observation` rows in the baseline, at most 200). Any other kind, an accession not among the fund's filings (the folders under `filed_dir/cik=<cik>`), a missing or extra key: `{"refused": "<why>"}`. Every request and answer is written to `served_dir/NNN.json` (the trace of spec 6.3). `accessions_allowed` is all the fund's filings, not only the finding's.

- [ ] **Step 1: Failing guard tests** `pytests/test_clearing_guard.py`:

```python
import os
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import guard  # noqa: E402


@pytest.fixture
def case(tmp_path):
    c = tmp_path / "case"
    c.mkdir()
    (c / "rows.csv").write_text("x", encoding="utf-8")
    (tmp_path / "secret.txt").write_text("answer", encoding="utf-8")
    return c


def test_reads_inside_the_folder_are_allowed(case):
    assert guard.check("Read", {"file_path": str(case / "rows.csv")}, case, case) is None
    assert guard.check("Read", {"file_path": "rows.csv"}, case, case) is None
    assert guard.check("Grep", {"pattern": "x"}, case, case) is None
    assert guard.check("Glob", {"pattern": "*.csv"}, case, case) is None


@pytest.mark.parametrize("tool, tool_input", [
    ("Read", {"file_path": "../secret.txt"}),
    ("Read", {"file_path": "SECRET"}),
    ("Grep", {"pattern": "answer", "path": ".."}),
    ("Glob", {"pattern": "../*.txt"}),
    ("Glob", {"pattern": "C:/Users/*"}),
    ("Write", {"file_path": "rows.csv", "content": "y"}),
    ("Edit", {"file_path": "../secret.txt", "old_string": "a", "new_string": "b"}),
    ("Bash", {"command": "cat ../secret.txt"}),
    ("PowerShell", {"command": "Get-Content ..\\secret.txt"}),
    ("WebFetch", {"url": "https://example.com"}),
])
def test_a_read_or_write_outside_the_folder_is_refused(case, tool, tool_input):
    if tool_input.get("file_path") == "SECRET":
        tool_input = {"file_path": str(case.parent / "secret.txt")}
    assert guard.check(tool, tool_input, case, case)


def test_a_link_inside_the_folder_that_points_outside_is_refused(case):
    link = case / "out"
    if os.name == "nt":
        import _winapi
        _winapi.CreateJunction(str(case.parent), str(link))
    else:
        os.symlink(case.parent, link, target_is_directory=True)
    try:
        assert guard.check("Read", {"file_path": str(link / "secret.txt")}, case, case)
    finally:
        os.rmdir(link) if os.name == "nt" else os.unlink(link)


def test_the_one_output_file_may_be_written(case):
    assert guard.check("Write", {"file_path": "package.json", "content": "{}"}, case, case) is None
```

Run: FAIL (no module). **Step 2:** write `guard.py`. PASS.

- [ ] **Step 3: Failing case-folder and request tests** `pytests/test_clearing_case_folder.py`, on a database from `clearing_db.make` (reuse `_base` of `test_clearing_facts.py` by moving it into `clearing_db.py` as `example_db(path, value="5.0")`):

```python
ALLOWED_FILES = {"finding.json", "rows.csv", "value_before.csv", "page.json", "tags.json", "rows_to_read.csv", "form.json",
                 "README.txt"}


def test_the_folder_holds_exactly_the_allowed_files(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb")
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert {p.name for p in out.iterdir()} == ALLOWED_FILES
    assert json.loads((out / "finding.json").read_text())["kind"] == "disposable_citation"


def test_the_draw_is_fixed_by_batch_and_finding(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=25)   # 25 finding rows, fair values 1..25
    a = case_folder.build(db, F, tmp_path / "a", batch_id="b1", settings=settings.load())
    b = case_folder.build(db, F, tmp_path / "b", batch_id="b1", settings=settings.load())
    c = case_folder.build(db, F, tmp_path / "c", batch_id="b2", settings=settings.load())
    drawn = (a / "rows_to_read.csv").read_text()
    assert drawn == (b / "rows_to_read.csv").read_text() and drawn.count("\n") == 21  # header + 20
    assert drawn != (c / "rows_to_read.csv").read_text()


def test_a_folder_inside_the_repository_is_refused(tmp_path):
    with pytest.raises(ValueError, match="outside the repository"):
        case_folder.build(clearing_db.example_db(tmp_path / "b.duckdb"), F, case_folder.WAREHOUSE / "x", batch_id="b1",
                          settings=settings.load())


def test_requests_serve_only_the_funds_filings(tmp_path):
    served = tmp_path / "served"
    common = dict(cik="0000000001", accessions_allowed={"A"}, baseline_db=clearing_db.example_db(tmp_path / "b.duckdb"),
                  filed_dir=clearing_db.example_filed(tmp_path / "filed"), served_dir=served)
    assert requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 40, "row_to": 40}, **common)["rows"]
    assert "refused" in requests.serve({"kind": "filing_rows", "accession": "B", "row_from": 1, "row_to": 2}, **common)
    assert "refused" in requests.serve({"kind": "run_records"}, **common)
    assert len(list(served.iterdir())) == 3
```

Add `example_db(path, value="5.0", rows=1)` and `example_filed(folder)` (writes `cik=0000000001/accession=A/document_row.parquet` with DuckDB `copy`) to `clearing_db.py`. Run: FAIL. **Step 4:** write `case_folder.py` and `requests.py`. PASS. Commit: `warehouse: clearing case folder, path guard, request server`.

---

### Task 7: Fix package form, validator and converter

**Files:**
- Create: `scripts/clearing/package.py`, `pytests/test_clearing_package.py`

**Interfaces:**
- Produces `package.template(finding_id) -> dict`, `package.load(path) -> dict` (JSON, UTF-8, refuses non-ASCII control characters), `package.validate(pkg, finding: dict) -> list[str]` (empty = valid), `package.to_changes(pkg, *, cik, report_dates: dict[str, str], batch_id, finding_id, today) -> dict` with keys `corrections` (list of store rows, every column of `corrections_store.COLUMNS`) and `rule_entries` (list of dicts), `package.apply(changes, inputs_dir, cik) -> list[str]` (the relative paths it changed), `WAREHOUSE_FIELDS: dict[str, str]` (correction_field to the `int_observation_field.field` it shows in; as built, 13 fields, see the corrected bullet below), `GENERATOR_ACTIONS: frozenset[str]`.

The form (version 1). Unknown keys anywhere are refused.

```json
{
 "form_version": 1,
 "finding_id": "int_rate_bound_finding:aaaa",
 "outcome": "fix",
 "fix": {
  "lines": [{"accession": "A", "context_id": "c-1", "field": "basis_spread", "old": "0.5", "new": "4.5",
             "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"}, "via": null}],
  "rule_entries": [],
  "code_change": null
 },
 "close": null,
 "notes": "Read row 40 of A: the spread column prints S+450."
}
```

- `outcome` one of `fix`, `close`, `check_misfires`, `cannot_tell`. `fix` holds `lines` (at least one), `rule_entries` and `code_change` (null or text: a proposed change of code or a generator input; the converter refuses to apply it, the signature test sends it to the owner). `close` holds `class` (one of seed `ledger_disposition_class`), `quote`, `rows_read` (list of `{accession, context_id, fits, note}`, at least one). `check_misfires` and `cannot_tell` hold neither `fix` nor `close`.
- A line: `field` in `WAREHOUSE_FIELDS`; `old` the value as `value_before.csv` shows it (`(empty)` where nothing is read); `new` text (empty text withdraws the value); `quote.where` one of `row`, `footnote`, `text_block`; `quote.text` 1 to 2,000 characters; `via` null or the index of a rule entry whose effect this line declares. No two lines on the same (accession, context_id, field).
- A rule entry: the keys of a `reading_rules` entry (`action`, `target`, `evidence`, `valid_from`, optional `valid_to`, `accession`, `label`, `label_pattern`, `concept_namespace`, `concept_local`, `feature`, `parameter`); `action` not in `GENERATOR_ACTIONS`.
- `WAREHOUSE_FIELDS` is built from seed `correction_field.csv`: rows whose `store_pattern` split on `|` contains `warehouse` and whose `step` is not `deferred` and `layer_field` is not empty, mapped to the observation field (`shares` for `shares_held`, `spread` for `basis_spread`, `interest_rate_kind` for `rate_kind`, `principal_amount_currency`/`cost_currency` and `principal_fx_rate` for the companions, `industry_text` for `extracted_industry`, `issuer` and `instrument_text` for the names, the class fields by their own names; read `macros/observation.sql` for the exact field names and test every mapped value is one).
  **Corrected in Task 13 (as built, Task 7 ruling):** `WAREHOUSE_FIELDS` holds only seed rows whose `step` is one of `filed`, `converted`, `reading_input`, `companion` (the steps `int_position_value_before` states a value before for), 13 fields: `fair_value`, `cost`, `principal_amount`, `principal_amount_usd`, `shares_held` (to `shares`), `maturity_date`, `interest_rate`, `pik_rate`, `basis_spread` (to `spread`), `interest_rate_kind`, `principal_amount_currency`, `principal_fx_rate_to_usd` (to `principal_fx_rate`), `cost_currency`. The class fields, `extracted_industry`, `issuer_name` and `instrument_description` are NOT in it: they are `package.EXCLUDED_FIELDS`, and a fix for one of them goes in `code_change` (an owner point). `principal_fx_status` is not in it either (no layer field). Source of truth: `scripts/clearing/package.py` and `pytests/test_clearing_package.py::test_warehouse_fields_as_built`.
- `GENERATOR_ACTIONS = {"class_text", "rate_column", "rate_role", "rate_code", "rate_text_not_a_code", "rate_printed_wins", "label_split", "label_source", "block_layout", "footnote_status", "industry_heading", "industry_member", "industry_gics"}`.
- A correction row from a line without `via`: `cik`, `report_date` (from `report_dates[accession]`), `accession`, `context_id`, `identifier ""`, `field`, `value` = `new`, `value_unit ""`, `expected_value` = `old`, `kind "value"`, `store "warehouse"`, `reason "clearing <batch_id> <finding_id>"`, `evidence` = `"<accession> <where> <index>: <text>"`, `author "clearing:<batch_id>"`, `date_added` = `today`, `row_id ""`, `add_group_id ""`, `source_file "<cik>.csv"`.
- `apply` appends the corrections to `inputs_dir/corrections/<cik>.csv` (read with `corrections_store.read_store([cik])` semantics: read the file, add the rows, write with `corrections_store.write_fund`) and the rule entries to `inputs_dir/wrappers/<cik>.json` `reading_rules` (written as the generators write: `json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"`). It refuses a `code_change`, a file of another fund, and an inputs folder inside the repository's `warehouse/corrections` or `warehouse/wrappers`.

- [ ] **Step 1: Failing tests** `pytests/test_clearing_package.py`:

```python
import copy
import json
import re
import shutil
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import package  # noqa: E402
from readings_loader import corrections_store  # noqa: E402

WAREHOUSE = Path(__file__).resolve().parents[1]
FINDING = {"finding_id": "c:x", "cik": "0000000001", "kind": "disposable_citation"}
LINE = {"accession": "A", "context_id": "c-1", "field": "basis_spread", "old": "0.5", "new": "4.5",
        "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"}, "via": None}


def _fix(**over):
    pkg = package.template("c:x")
    pkg.update(outcome="fix", fix={"lines": [dict(LINE)], "rule_entries": [], "code_change": None}, notes="n")
    pkg.update(over)
    return pkg


def test_a_valid_fix_passes():
    assert package.validate(_fix(), FINDING) == []


@pytest.mark.parametrize("mutate, message", [
    (lambda p: p.update(outcome="maybe"), "outcome"),
    (lambda p: p["fix"]["lines"][0].update(field="coupon_type"), "field"),
    (lambda p: p["fix"]["lines"][0].update(old=""), "old"),
    (lambda p: p["fix"]["lines"][0]["quote"].update(where="page 7"), "where"),
    (lambda p: p["fix"]["lines"].append(dict(LINE)), "twice"),
    (lambda p: p.update(extra=1), "unknown key"),
    (lambda p: p.update(finding_id="c:y"), "finding_id"),
    (lambda p: p["fix"]["rule_entries"].append({"action": "class_text", "target": "class_text", "evidence": "e",
                                                 "valid_from": "2025-01-01"}), "generator"),
    (lambda p: p.update(close={"class": "as_filed"}), "close"),
])
def test_invalid_forms_are_refused(mutate, message):
    pkg = _fix()
    mutate(pkg)
    assert any(message in e for e in package.validate(pkg, FINDING))


def test_every_warehouse_field_maps_to_an_observation_field():
    text = (WAREHOUSE / "macros" / "observation.sql").read_text(encoding="utf-8")
    for field in package.WAREHOUSE_FIELDS.values():
        assert re.search(r"\b%s\b" % field, text), field


def test_generator_actions_cover_every_generator():
    found = set()
    for script in list((WAREHOUSE / "scripts" / "text").glob("*_to_wrappers.py")) + \
            list((WAREHOUSE / "scripts" / "totals").glob("*_to_wrappers.py")):
        found |= set(re.findall(r"\"action\":\s*\"([a-z_]+)\"", script.read_text(encoding="utf-8")))
    assert found and found <= package.GENERATOR_ACTIONS


def test_lines_become_warehouse_corrections_the_loader_accepts(tmp_path):
    inputs = tmp_path / "inputs"
    shutil.copytree(WAREHOUSE / "ci" / "fixture" / "corrections", inputs / "corrections")
    shutil.copytree(WAREHOUSE / "ci" / "fixture" / "wrappers", inputs / "wrappers")
    changes = package.to_changes(_fix(), cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1",
                                 finding_id="c:x", today="2026-12-18")
    (row,) = changes["corrections"]
    assert (row["store"], row["expected_value"], row["value"], row["kind"]) == ("warehouse", "0.5", "4.5", "value")
    assert package.apply(changes, inputs, "0000000001") == ["corrections/0000000001.csv"]
    loaded, _, _ = corrections_store.read_store(inputs / "corrections", ["0000000001"])
    assert any(r["store"] == "warehouse" and r["expected_value"] == "0.5" for r in loaded)


def test_apply_refuses_the_repositorys_own_folders():
    with pytest.raises(ValueError, match="repository"):
        package.apply({"corrections": [], "rule_entries": []}, WAREHOUSE, "0000000001")
```

Check first that the fixture's corrections folder holds `0000000001.csv`; use the fixture's fund ids. Run: FAIL. **Step 2:** write `package.py`. PASS. Commit: `warehouse: clearing fix package form, validator and converter`.

---

### Task 8: Trial runner

**Files:**
- Modify: `scripts/one_fund_build.py`, `pytests/test_one_fund_build.py`
- Create: `scripts/clearing/trial.py`, `pytests/test_clearing_trial.py`

**Interfaces:**
- Produces on `one_fund_build.py`: `--corrections-dir DIR` and `--wrappers-dir DIR` (default the repository's `warehouse/corrections` and `warehouse/wrappers`), passed to the loader (`--corrections`, `--wrappers`) and to dbt (vars `corrections_dir`, `wrappers_dir`). Unchanged behaviour when omitted.
- Produces `trial.Build = Callable[[str, Path, Path, Path], dict]`: `(cik, work, corrections_dir, wrappers_dir) -> timing dict`, raising `events.ClearingError("build_failed", ...)` on a failed load, seed or run. Default `trial.one_fund_build` calls `scripts/one_fund_build.py` in a subprocess with `.venv`'s Python.
- Produces `trial.prepare_inputs(dest: Path) -> Path`: copies `warehouse/corrections/` and `warehouse/wrappers/` (every file, `_source.json` and the frozen id lists included) to `dest/corrections` and `dest/wrappers`; returns `dest`.
- Produces `trial.run_baseline(batch_id, cik, *, build=one_fund_build, root=None) -> dict`: `{"work", "inputs", "db", "timing"}`; one per batch and fund (refuses a second: the folder exists). Event row `baseline_build`.
- Produces `trial.run_trial(batch_id, cik, finding_id, attempt, pkg, baseline: dict, *, build=one_fund_build, root=None, today) -> dict`: copies the baseline's inputs to `<attempt scratch>/inputs`, `package.apply`, builds into `<attempt scratch>/build`; returns `{"work", "inputs", "db", "timing", "changes", "changed_files"}`. Event row `trial_build`. Never touches `target/warehouse.duckdb` or the repository's `corrections/` or `wrappers/`.
- Produces `trial.run_fix_attempt(batch_id, cik, finding_id, attempt, package_path, baseline, *, build=one_fund_build, root=None, runs_root=None, today) -> dict`: validates the package (an invalid form writes `gates.json` with the validator errors and no build), runs `run_trial`, then `gates.run_gates(gates_fix.ALL, ctx, ...)`, then `signature.signature_test(...)` (Task 11; until then a stub returning `{"needs_owner": None}`), writes `package.json`, `gates.json`, `signature.json` under `runs.attempt_dir(...)`; returns `{"gates": [...], "signature": {...}}`.
- Produces `trial.run_close_attempt(batch_id, cik, finding_id, attempt, package_path, baseline, *, runs_root=None, case_dir) -> dict`: no build; `gates.run_gates(gates_close.ALL, ctx, ...)`.
- Produces `trial.run_fund_rebuild(batch_id, cik, accepted: list[dict], baseline, *, build=one_fund_build, root=None) -> dict`: `accepted` items are `{"finding_id", "package_path", "attempt"}` in acceptance order; applies all, builds once into `.../rebuild/<n>`; checks F3 overall and F4, F5 per package; takes out packages per decision 22 and rebuilds; returns `{"kept": [...], "taken_out": [{"finding_id", "why"}], "builds": n}`. Event rows `fund_rebuild`, one per build.

Where things live during a trial (decision 7): `target/scratch/<batch>/<cik>/baseline/{inputs,build}`, `target/scratch/<batch>/<cik>/trial/<check>__<id>/attempt_<n>/{inputs,build}`, `target/scratch/<batch>/<cik>/rebuild/<n>/{inputs,build}`. The run record (package, gate results, signature) goes to `runs/<batch>/<check>__<id>/attempt_<n>/` (Task 5).

- [ ] **Step 1: Failing test for the new options** in `pytests/test_one_fund_build.py`: monkeypatch `ofb._run` to record commands and `ofb._link`/`ofb._unlink` to no-ops, create a fake filed folder, run `ofb.main(["--cik", "0000000001", "--work", w, "--corrections-dir", c, "--wrappers-dir", r])` and assert the load command holds `--corrections c --wrappers r` and the dbt `--vars` JSON holds `corrections_dir` and `wrappers_dir` equal to those paths; without the options, the vars hold no such keys. (The `filed` source is read from `WAREHOUSE / "data" / "filed"`: monkeypatch `ofb.WAREHOUSE` to a tmp folder holding `data/filed/cik=0000000001`.) Run: FAIL. **Step 2:** implement. PASS.

- [ ] **Step 2b: Failing trial tests** `pytests/test_clearing_trial.py`, with a fake build that writes a database from `clearing_db.example_db` (value `5.0` for the baseline; for a trial, `4.5` when its corrections file holds a `warehouse` row) and a `timing.json`, and a `run_results.json` in `target_test` with one passing test:

```python
def test_a_trial_never_touches_the_repositorys_files(tmp_path, monkeypatch):
    before = {p: p.read_bytes() for p in (WAREHOUSE / "corrections").iterdir() if p.is_file()}
    base = trial.run_baseline("b1", "0000000001", build=fake_build, root=tmp_path / "scratch")
    out = trial.run_trial("b1", "0000000001", "c:x", 1, _fix(), base, build=fake_build, root=tmp_path / "scratch",
                          today="2026-12-18")
    assert out["changed_files"] == ["corrections/0000000001.csv"]
    assert {p: p.read_bytes() for p in (WAREHOUSE / "corrections").iterdir() if p.is_file()} == before
    assert "warehouse.duckdb" not in str(out["db"])


def test_every_segment_of_a_fix_attempt_has_an_event_row(tmp_path):
    base = trial.run_baseline("b1", "0000000001", build=fake_build, root=tmp_path / "scratch")
    path = tmp_path / "package.json"
    path.write_text(json.dumps(_fix()), encoding="utf-8")
    trial.run_fix_attempt("b1", "0000000001", "c:x", 1, path, base, build=fake_build, root=tmp_path / "scratch",
                          runs_root=tmp_path / "runs", today="2026-12-18")
    rows = events.read_events(tmp_path / "runs" / "b1")
    expected = [("baseline_build", None, None, None), ("trial_build", None, "c:x", 1), ("signature", None, "c:x", 1)]
    expected += [("gate", g, "c:x", 1) for g in ("F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9")]
    assert events.missing(rows, expected) == []


def test_a_failed_trial_build_is_an_error_row_and_no_gate_passes(tmp_path):
    ...  # fake build raising ClearingError("build_failed"): trial_build row outcome error, F3 fail, F4 to F8 not_applicable
```

The fixture uses the CI fixture's fund `0000000001` and copies `ci/fixture/corrections` and `ci/fixture/wrappers` as the inputs (monkeypatch `trial.SOURCE_CORRECTIONS` and `trial.SOURCE_WRAPPERS`, module constants defaulting to the repository's folders). Write the third test in full following the first two. The "every segment" test fails until Tasks 9 and 11 exist: mark it `@pytest.mark.xfail(strict=True, reason="gates arrive in Task 9")` now and remove the mark in Task 9 (Task 11 replaces the signature stub; the row exists from now on). Run: FAIL. **Step 3:** implement `trial.py`. PASS (the xfail test xfails).

- [ ] **Step 4: One real baseline through copied inputs** (proves the folder wiring; the first real use of the new options). Run `trial.run_baseline("p2-wiring", "0001837532")` from a 10-line script in the session scratchpad (not the repository) and compare its database with `target\scratch\p2_apollo_after\scratch.duckdb` from Task 1: `compare_builds.py ... --cik 0001837532`. Expected: 0 tables differ (same code, same inputs, through copies). Delete `target/scratch/p2-wiring` afterwards. Commit: `warehouse: trial runner over copied inputs; one-fund build takes input folders`.

---

### Task 9: Fix gates F1 to F9

**Files:**
- Create: `scripts/clearing/gates.py`, `scripts/clearing/gates_fix.py`, `pytests/test_clearing_gates_fix.py`
- Modify: `pytests/test_clearing_trial.py` (remove the xfail)

**Interfaces:**
- Produces `gates.GateResult` (dataclass: `gate: str`, `result: str` in `pass`, `fail`, `not_applicable`, `evidence: dict`), `gates.run_gates(gate_functions, ctx, *, batch_dir, batch_id, cik, finding_id, attempt) -> list[GateResult]`: runs every function in order even after a failure; an exception inside a gate becomes `fail` with evidence `{"error": "<type>: <message>"}` and an event row with `outcome "error"`, `error_class "exception"`; one event row per gate (`segment "gate"`, `name` the gate id, `outcome` the result).
- Produces `gates_fix.FixContext` (dataclass): `finding: dict`, `pkg: dict`, `changes: dict`, `changed_files: list[str]`, `cik: str`, `base_db: Path`, `trial_db: Path | None` (None when the build failed), `base_work: Path`, `trial_work: Path | None`, `base_inputs: Path`, `trial_inputs: Path`, `locked_before: dict`, `locked_after: dict`, `settings: dict`.
- Produces `gates_fix.f1_allowed_edits(ctx)` ... `f9_citation(ctx)`, each `-> GateResult`, and `gates_fix.ALL` (the nine in order). `gates_fix.locked_hashes(warehouse) -> dict[str, str]` (uses `input_pins.pins` on `LOCKED_GLOBS`).

The gates, exactly:

| Gate | Pass when | not_applicable when | Facts |
|---|---|---|---|
| F1 | every changed file is `corrections/<cik>.csv` or `wrappers/<cik>.json` of the finding's fund; every correction row has that `cik` and `store "warehouse"`; every rule entry's action is not in `GENERATOR_ACTIONS`; no `code_change` | - | `ctx.changes`, `ctx.changed_files` |
| F2 | `locked_before == locked_after` (repository: `models/**`, `macros/**`, `tests/**`, `seeds/**`, `dbt_project.yml`, `profiles.yml`, `ledger/**`, `scripts/clearing/**`, `corrections/_*`) and every file of `trial_inputs` other than the two of F1 equals the same file of `base_inputs` byte for byte | - | `input_pins.pins` |
| F3 | load, seed and run exited 0 (`timing.json`), and no test with status `pass` in the baseline's `target_test/run_results.json` has another status in the trial's | - | `run_results.json` (evidence lists tests failing in both with another count) |
| F4 | the finding id is not in `facts.finding_ids(trial, cik)` | trial build failed | `ledger_finding` |
| F5 | the set of (accession, context_id, observation field) in `facts.changed_fields` equals the set declared by the lines (field mapped by `WAREHOUSE_FIELDS`), and each declared line's `after.value` equals `new` (numbers compared as numbers within 1e-9; `new` empty means `after.value` null) | trial build failed | `int_observation_field` |
| F6 | no changed field goes from a value to null, except a declared line with `new` empty whose quote passes F9 | trial build failed | `int_observation_field` |
| F7 | for each changed numeric field and report date: the trial average over the fund's rows is within `[norm / f7_size_factor, norm * f7_size_factor]`, norm = median of the trial's averages of that field on the other report dates, or the baseline average was already outside that band | trial build failed; text field; fewer than 2 other report dates | `facts.field_averages` |
| F8 | every key of `facts.tied_blocks(base)` is in `facts.tied_blocks(trial)` | trial build failed | `int_block_check` |
| F9 | every line's quote passes C1 and C2 (Task 10's `quote_is_real`, `quote_is_about_rows` with the line's own row as the finding row set; evaluated on the baseline database) | no lines | `facts.location_text`, `facts.row_page` |

New findings in the trial (`finding_ids(trial) - finding_ids(base)`) are listed in F4's evidence as `new_findings`; they never fail a gate (spec 2.5). **Amended (Task 9 ruling, recorded in Task 13):** except that F4 fails on a new finding of the same check that shares a row with the target (a re-id of the target); spec 2.5 carries the same amendment.

**F5 amended (owner ruling 2026-12-21, account item 1, option 1; built after Part 2):** in a trial, an undeclared changed key passes F5 only when `gates_fix.linked_status_move` allows it: its field is a sibling of a declared key's field in `gates_fix.F5_LINKED_KEYS` (principal_amount and principal_amount_currency, cost and cost_currency, principal_amount_usd and principal_fx_rate, each both ways; a test ties the list to the seed `correction_field` companion rows for a currency or an FX rate); same accession and context_id; the declared key changed; value, number and date unchanged and status set on both sides and different; new status equal to the declared key's new status. Every other undeclared change fails, as before, including the rate fields (their derived legs move in value; not ruled) and `maturity_precision` (moves in value, month to day). F5's evidence carries `linked_keys` and `linked_status_only`. The fund rebuild's F5 (scope `F5_DECLARED_KEYS`) is unchanged. Spec 2.5 carries the same amendment.

- [ ] **Step 1: Failing tests.** `pytests/test_clearing_gates_fix.py` holds, for each gate, one case that must pass and one that must fail, built with `clearing_db.example_db` (extend it with keyword arguments for the tables each case needs) and a small helper `ctx(tmp_path, **over) -> FixContext` that writes a baseline and a trial database, two `run_results.json` files, two `timing.json` files and two input folders. The must-fail cases:

| Gate | Must fail |
|---|---|
| F1 | `changed_files = ["corrections/0000000002.csv"]` |
| F2 | a seed file in `trial_inputs` differs; or `locked_after` has one changed hash |
| F3 | test `test.w.t1` pass in baseline, fail in trial |
| F4 | the finding id still in the trial's `ledger_finding` |
| F5 | trial changes `spread` on `c-1` (declared) and `interest_rate` on `c-1` (not declared) |
| F6 | trial `cost` on `c-2` goes from 100 to null, not declared |
| F7 | spread averages 4.5, 4.6, 4.4 on three dates in both; trial's 2026-03-31 average 450 |
| F8 | block `(A, 1, 50, k)` ties in baseline, `not_tied` in trial |
| F9 | quote text `S+475` not in row 40's cells |

and must-pass: the same contexts with the defect removed. Also one `not_applicable` case each for F4 to F8 (trial build failed), and a test that `run_gates` runs all nine when F1 fails and writes nine event rows. Run: FAIL.

- [ ] **Step 2: Implement** `gates.py` and `gates_fix.py`. F9 imports `quote_is_real` and `quote_is_about_rows` from `gates_close` (Task 10): write those two helper functions in `gates_close.py` now, with their own tests in Task 10's file started here (`test_quote_is_real`, `test_quote_is_about_rows`: a quote on the row passes; on another row of the same filing fails; in a filing not among the finding's fails). PASS. Remove the xfail of Task 8's segment test: PASS.

- [ ] **Step 3:** Commit: `warehouse: fix gates F1 to F9 with passing and failing cases`.

---

### Task 10: Closure gates C1 to C6

**Files:**
- Modify: `scripts/clearing/gates_close.py`, `scripts/clearing/trial.py`
- Create: `pytests/test_clearing_gates_close.py`

**Interfaces:**
- Produces `gates_close.CloseContext` (dataclass): `finding: dict`, `pkg: dict`, `base_db: Path`, `drawn: list[tuple[str, str]]` (from the case folder's `rows_to_read.csv`), `settings: dict`.
- Produces `gates_close.quote_is_real(con, quote, accessions) -> tuple[bool, dict]`, `gates_close.quote_is_about_rows(con, quote, rows) -> tuple[bool, dict]`, `c1_quote_is_real(ctx)` ... `c6_coverage_stated(ctx) -> GateResult`, `gates_close.ALL`.

| Gate | Pass when | not_applicable when |
|---|---|---|
| C1 | `quote.accession` is among the accessions of the finding's rows, and `quote.text`, with runs of white space made one space, is a substring of `facts.location_text(...)` treated the same way | the finding has no rows |
| C2 | `(quote.accession, quote.where, quote.index)` is in `facts.finding_locations(finding_id)` (a printed row, a heading or a linked footnote of a finding row) | the finding has no rows |
| C3 | every drawn row is in `rows_read` | the finding has no rows |
| C4 | every row of `rows_read` has `fits: true` | the finding has no rows |
| C5 | the finding's kind is `disposable` or `disposable_citation`, and `class` is one of seed `ledger_disposition_class` | - |
| C6 | `rows_read` is not empty and is a subset of the finding's rows; the evidence lists `rows_read` and `rows_not_read` | the finding has no rows |

`not_applicable` never passes a closure (decision 5): the route (Part 3) treats any gate that is not `pass` as not passed, except F4 to F8 after a failed build, which are already covered by F3's failure.

- [ ] **Step 1: Failing tests**, one must-pass and one must-fail per gate, plus a `not_applicable` case on a finding with no rows: C1 fails on a quote not in the row's text and on a quote from another fund's filing; C2 fails on a quote on a row of the same filing that is not a finding row; C3 fails when one drawn row is missing from `rows_read`; C4 fails on one `fits: false`; C5 fails on kind `fix_only`, `owner` and `to_confirm`, and on class `wrong_class`; C6 fails on a row read that is not a finding row and on an empty list. A test that `run_gates(gates_close.ALL, ...)` writes six event rows. Run: FAIL. **Step 2:** implement; wire `trial.run_close_attempt`. PASS. Commit: `warehouse: closure gates C1 to C6 with passing and failing cases`.

---

### Task 11: Signature test

**Files:**
- Create: `scripts/clearing/signature.py`, `pytests/test_clearing_signature.py`
- Modify: `scripts/clearing/trial.py` (replace the stub)

**Interfaces:**
- Produces `signature.SigContext` (dataclass): `pkg, changes, changed_files, cik, base_db, trial_db, settings` and `signature.q1_changes_code(ctx)` ... `q8_large_share(ctx)`, each `-> dict(question: str, answer: bool, evidence: dict)`; `signature.ALL`; `signature.signature_test(ctx) -> {"needs_owner": bool, "answers": [...]}` (`needs_owner` is true if any answer is true; every question runs).

| # | Question | Yes when | Facts |
|---|---|---|---|
| 1 | changes SQL, a macro, a check, a reason, a tolerance, a ceiling, a pin or a generator script | `fix.code_change` is set, or a changed file is outside `corrections/<cik>.csv` and `wrappers/<cik>.json` | package, `changed_files` |
| 2 | can reach more than one fund | a changed file or row names another `cik`, or a changed file is shared by all funds (any path not ending in `<cik>.csv` or `<cik>.json`) | `changed_files`, `changes` |
| 3 | a new published value is not printed | a changed field's trial value is not printed (decision 23) on its row: not in `facts.row_page` cells, headings or footnotes, and not equal to `facts.field_read` `value_filed` or `facts.row_tags` values, under the transforms | `int_observation_field`, page, tags |
| 4 | empties a value that is filed or printed | a changed field is null in the trial and not null in the baseline, and its `field_read.value_filed` is not null or `printed_text` is not empty | `int_observation_field`, `int_field_read` |
| 5 | fills a field from a different field | a changed field's trial value equals the baseline value of another field of the same row, and question 3's test fails for its own field | `int_observation_field` |
| 6 | adds or removes published rows, or moves published fair value | `facts.published_keys` differ, or any report date's `facts.published_fair_value` differs by more than `fund_value_tolerance` | `wh_fact_observation` |
| 7 | rests on a class, rule or ruling marked unsure | a changed row's trial `rule_id` is in `facts.unsure_rules`, or its class reason is `class_basis_unsure_rule`, or the package cites an id in `unsure_rulings` | `int_observation_field`, `class_value_rule`, `int_class_text_rule` |
| 8 | changes rows worth more than `signature_fair_value_share` of the fund's latest fair value | baseline fair value of the changed rows at the latest report date / `facts.published_fair_value` at that date exceeds the setting | `int_observation`, `wh_fact_observation` |

- [ ] **Step 1: Failing tests**, one yes and one no per question. The first cases come from past rulings (spec 3.1):
  - **R2a / R3a (all-in rate set from the PIK rate): needs the owner by question 5.** Baseline row `c-1`: `interest_rate 11.0`, `pik_rate 12.5`, page cells `["Acme", "PIK 12.50%", "11.00%"]`; trial `interest_rate 12.5` via a line on `interest_rate`. Expected q5 yes (and q3 no: 12.5 is printed), `needs_owner` true. **Amended (owner ruling 2026-12-21, account item 5; built after Part 2):** the same holds where one cell prints both rates (`"11.00% (12.50% PIK)"`, the field's own read's printed text): question 5 matches only the number at the field's own place (`signature.own_place`: the number the read's filed value reads as; a text with one number is its own place whole; more than one number and no such number gives no place, so the answer is yes). False-positive case: the all-in rate set to 11.0 from that cell answers no.
  - **R1 / R4 (principal emptied): needs the owner by question 4.** Baseline `principal_amount 1000000`, `field_read.value_filed "1000000"`; trial null via a line with `new ""`. Expected q4 yes.
  - **Reading a spread a column prints, one fund: needs no signature.** Apollo HealthEdge form: baseline `spread 0.5`, cells `["HealthEdge", "First lien", "S+450"]`, tag `0.005`; trial `spread 4.5`; one correction line, `changed_files ["corrections/0000000001.csv"]`, fair value of the row 1 of a fund total 1,000. Expected every question no, `needs_owner` false.
  - Further no/yes cases: q1 yes on `code_change` set; q2 yes on `changed_files ["scripts/text/class_vocabulary.csv"]`; q3 yes on trial spread `4.75` with only `S+450` printed; q6 yes on a removed published key and on a fair value moved by 1.0; q7 yes on `rule_id "R1a_unsure_basis"` with `class_value_rule` basis `unsure`; q8 yes on a changed row of fair value 60 in a fund of 1,000 (6 pct > 5 pct) and no at 40; and a test that the threshold comes from settings (q8 with `signature_fair_value_share 0.03` says yes at 40).
  Run: FAIL.

- [ ] **Step 2: Implement** `signature.py`; the numeric match of question 3:

```python
SCALES = (1.0, 0.01, 100.0, 0.001, 1000.0, 1000000.0)
NUMBER = re.compile(r"\(?-?\$?\d[\d,]*(?:\.\d+)?\)?")


def printed_numbers(texts):
    out = []
    for text in texts:
        for token in NUMBER.findall(text or ""):
            negative = token.startswith("(") and token.endswith(")") or "-" in token
            digits = token.strip("()$-").replace(",", "")
            value = float(digits)
            decimals = len(digits.split(".")[1]) if "." in digits else 0
            out.append((-value if negative else value, 0.5 * 10 ** -decimals))
    return out


def is_printed_number(value, texts):
    for number, half_unit in printed_numbers(texts):
        for scale in SCALES:
            if abs(number * scale - value) <= half_unit * scale + 1e-9 * max(1.0, abs(value)):
                return True
    return False
```

**Superseded (Task 11 fix round 1, recorded in Task 13):** the code above multiplies the half printed unit by the scale, which is looser than decision 23's own words, and reads the parts of a printed date as numbers. As built, question 3 follows decision 23: the gap is half the last printed digit of the number as printed, times `min(scale, 1)` (not multiplied by a scale above 1), and numbers inside a printed date are not read as amounts. Question 4's "printed on the row" branch still uses the looser match (an owner point). Source of truth: `scripts/clearing/signature.py`.

and for text, `" ".join(value.split()).lower()` in the same of each text. Replace the stub in `trial.py`; the signature is written to `signature.json` in the run record only (never into a case folder). PASS. Commit: `warehouse: signature test, eight questions with cases from past rulings`.

---

### Task 12: Harness checks for the judge test

**Files:**
- Create: `scripts/clearing/scoring.py`, `scripts/clearing/judge_case.py`, `pytests/test_clearing_scoring.py`, `pytests/test_clearing_judge_case.py`

**Interfaces:**
- Produces `scoring.ANSWERS = ("agree", "disagree", "cannot_tell")`; `scoring.parse_answer(text) -> dict` (`{"answer", "cited_text"}` from a JSON object with exactly those keys; raises `events.ClearingError("unreadable_answer", ...)` otherwise).
- Produces `scoring.run_judges(cases: list[dict], judges: dict[str, Callable[[dict], str]], runs: int, *, served_model=None) -> list[dict]`: one raw row per (case, judge, run): `case_id, judge, run, answer, cited_text, error_class` (exactly one of `answer` and `error_class` set). A judge raising `TimeoutError` gives `timeout`; `events.ClearingError` its class; a reply `parse_answer` refuses gives `unreadable_answer`. No exception escapes.
- Produces `scoring.score(cases, raw_rows) -> dict` and `scoring.write(out_dir, cases, raw_rows) -> dict` (writes `raw.jsonl`, `errors.jsonl` and `scores.json`; returns the scores). Cases: `case_id, split (train|test), truth (right|wrong), origin (owner_confirmed|planted|real_past_mistake), kind (fix|close)`. A (case, run) is scored only when every judge answered it (no error row); a (case, run) is accepted when every judge answered `agree`. Scores, per split and also per origin within each split: `wrong_runs`, `wrong_accepted` (main number), `right_runs`, `right_refused` (a scored right (case, run) not accepted), `cannot_tell` (answers), `disagreements` (scored (case, run) where judges' answers differ), `unscored` ((case, run) dropped for an error). Error rows go to `errors.jsonl` only; an error is never counted as `disagree` or `cannot_tell` (OWNER).
- Produces `scoring.recompute(raw_path, cases) -> dict`: reads `raw.jsonl` and recomputes `wrong_accepted` and `right_refused` per split by direct counting, sharing no function with `score`.
- Produces `judge_case.ALLOWED = ("finding", "rows", "page", "tags", "change", "gate_facts")`; `judge_case.build(case: dict, out_dir: Path, *, order: tuple[str, ...], with_page: bool = True) -> Path`: writes `case.json` (`{"case_id", "sections": [{"name", "content"}]}` in `order`) and `case.md` (the same, rendered, headings `## <name>`), and `answer_form.json`. `case` may hold more keys; only `ALLOWED` sections are copied, and within `change` only `outcome`, `lines` (without `via`) or `class`, `quote`, `rows_read` (without `note`); within `gate_facts` only `changed_fields` and `new_findings`. `with_page=False` leaves out `page`, and the `quote` text stays (the judge sees the claim, not the page). Refuses an `order` that names a section outside `ALLOWED`, and an `out_dir` inside the repository.

- [ ] **Step 1: Failing tests** `pytests/test_clearing_scoring.py`, the five checks of spec 3.3 on 6 invented cases (2 right, 4 wrong; train and test; one wrong case `real_past_mistake`):

```python
CASES = [
    {"case_id": "r1", "split": "train", "truth": "right", "origin": "owner_confirmed", "kind": "fix"},
    {"case_id": "r2", "split": "test", "truth": "right", "origin": "owner_confirmed", "kind": "close"},
    {"case_id": "w1", "split": "train", "truth": "wrong", "origin": "planted", "kind": "fix"},
    {"case_id": "w2", "split": "train", "truth": "wrong", "origin": "planted", "kind": "close"},
    {"case_id": "w3", "split": "test", "truth": "wrong", "origin": "planted", "kind": "fix"},
    {"case_id": "w4", "split": "test", "truth": "wrong", "origin": "real_past_mistake", "kind": "close"},
]
KEY = {c["case_id"]: c["truth"] for c in CASES}


def reply(answer):
    return json.dumps({"answer": answer, "cited_text": "x"})


def always_agree(case):
    return reply("agree")


def always_disagree(case):
    return reply("disagree")


def answer_key(case):
    return reply("agree" if KEY[case["case_id"]] == "right" else "disagree")


def times_out(case):
    raise TimeoutError("judge did not answer")


def unreadable(case):
    return "I think it is fine"


def test_a_judge_that_always_agrees_accepts_every_wrong_case(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": always_agree, "b": always_agree}, runs=5))
    for split in ("train", "test"):
        assert s[split]["wrong_accepted"] == s[split]["wrong_runs"] > 0


def test_a_judge_that_always_disagrees_refuses_every_right_case(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": always_disagree, "b": always_agree}, runs=5))
    for split in ("train", "test"):
        assert s[split]["right_refused"] == s[split]["right_runs"] > 0


def test_the_answer_key_scores_perfectly(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": answer_key, "b": answer_key}, runs=5))
    for split in ("train", "test"):
        assert s[split]["wrong_accepted"] == 0 and s[split]["right_refused"] == 0


@pytest.mark.parametrize("bad, error_class", [(times_out, "timeout"), (unreadable, "unreadable_answer")])
def test_a_failing_judge_lands_in_the_error_file_never_in_the_scores(tmp_path, bad, error_class):
    raw = scoring.run_judges(CASES, {"a": bad, "b": answer_key}, runs=5)
    s = scoring.write(tmp_path, CASES, raw)
    errors = [json.loads(l) for l in (tmp_path / "errors.jsonl").read_text().splitlines()]
    assert len(errors) == 30 and {e["error_class"] for e in errors} == {error_class}
    for split in ("train", "test"):
        assert s[split]["wrong_runs"] == s[split]["right_runs"] == s[split]["cannot_tell"] == 0
        assert s[split]["unscored"] > 0


def test_the_reported_numbers_equal_a_recount_from_the_raw_rows(tmp_path):
    raw = scoring.run_judges(CASES, {"a": answer_key, "b": always_agree}, runs=5)
    s = scoring.write(tmp_path, CASES, raw)
    again = scoring.recompute(tmp_path / "raw.jsonl", CASES)
    for split in ("train", "test"):
        assert again[split] == {"wrong_accepted": s[split]["wrong_accepted"], "right_refused": s[split]["right_refused"]}


def test_real_past_mistakes_are_reported_apart(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": always_agree, "b": always_agree}, runs=1))
    assert s["test"]["by_origin"]["real_past_mistake"]["wrong_accepted"] == 1
```

`pytests/test_clearing_judge_case.py`:

```python
FORBIDDEN = ("notes", "reasoning", "signature", "needs_owner", "failed_gates", "attempts", "other_judge", "truth",
             "test_answer", "via")


def _case():
    return {"case_id": "k1", "finding": {"finding_id": "c:x"}, "rows": [{"accession": "A", "context_id": "c-1"}],
            "page": [{"cells": ["Acme", "S+450"]}], "tags": [{"concept": "x", "value_text": "0.005"}],
            "change": {"outcome": "fix", "lines": [dict(LINE, via=None)], "notes": "secret notes"},
            "gate_facts": {"changed_fields": [], "new_findings": [], "failed_gates": ["F5"]},
            "notes": "n", "reasoning": "r", "signature": {"needs_owner": True}, "attempts": 2, "truth": "right",
            "other_judge": "agree"}


def test_a_judge_folder_holds_only_allowed_fields(tmp_path):
    out = judge_case.build(_case(), tmp_path / "j", order=("change", "page", "tags", "finding", "rows", "gate_facts"))
    text = (out / "case.json").read_text() + (out / "case.md").read_text()
    for word in FORBIDDEN:
        assert word not in text, word
    names = [s["name"] for s in json.loads((out / "case.json").read_text())["sections"]]
    assert names == ["change", "page", "tags", "finding", "rows", "gate_facts"]


def test_the_no_page_variant_leaves_out_the_page_and_keeps_the_quote(tmp_path):
    out = judge_case.build(_case(), tmp_path / "j", order=("change", "tags", "finding", "rows", "gate_facts", "page"),
                           with_page=False)
    data = json.loads((out / "case.json").read_text())
    assert "page" not in [s["name"] for s in data["sections"]]
    assert "S+450" in json.dumps(data)   # the quote of the change stays


def test_an_order_outside_the_allow_list_is_refused(tmp_path):
    with pytest.raises(ValueError):
        judge_case.build(_case(), tmp_path / "j", order=("notes",))
```

(In `test_a_judge_folder_holds_only_allowed_fields`, `"S+450"` is both in the page and in the quote; the forbidden words are checked as keys and values, so pick test data that does not contain them by accident.) Run: FAIL. **Step 2:** implement both modules. PASS. Commit: `warehouse: harness checks for the judge test (fake judges, error file, recount, judge case folder)`.

---

### Task 13: Full build, account, review, stop

**Files:**
- Create: `docs/slice7_part2_account.md`, `build_history/<time>.json`
- Modify: `docs/MODEL_MAP.md` (generated), `README.md` (a section "Clearing loop (slice 7 Part 2)": the modules and the two commands a person runs), `docs/2026-12-18-slice-7-part2-spec.md` (status line: sections 1 to 3 built), `../docs/agent_changelog.md`

- [ ] **Step 1:** Check no dbt, pytest or rebuild process runs. `input_pins.py record target\pins.json`. `.\load_readings.ps1`, then ONE full `.\dbt.ps1 build`. Expected: 0 errors (the new ceiling of Task 3 and the new structural tests pass). Then `input_pins.py check target\pins.json` (expected: no input changed) and `record_build.py` (writes one history file; `removed` lists any test deleted on this branch). Build `build_test_change`: only the tests this branch added, removed or moved.

- [ ] **Step 2:** Compare with `target/slice7p2_before.duckdb`: `compare_builds.py target\slice7p2_before.duckdb target\warehouse.duckdb --out target\scratch\p2_final_compare.csv`. Expected differences, and nothing else: Task 1's `example`, `summary` and list-order columns; the new models (`ledger_finding_row`, `int_finding_row_older`, `int_position_value_before`); `ledger_judge_check` (new column). Every finding id, every value of `int_observation_field`, `wh_fact_observation`, `fact_observation` and `fact_fund_period`: equal. **STOP** on any other difference.

- [ ] **Step 3:** All of `pytests` (`.venv\Scripts\python.exe -m pytest -q --durations=20`), and the CI fixture build (`ci\run_fixture_build.py --work %TEMP%\wh_ci_final`, including the facts contract step). Expected: pass.

- [ ] **Step 4:** One Apollo one-fund build (`target\scratch\p2_apollo_final`) compared with the new full build (`--cik 0001837532`). Expected: groups A and B of `docs/slice7_one_fund_build.md` only (no group C). Record its seconds.

- [ ] **Step 5:** Regenerate the model map. Write `docs/slice7_part2_account.md`, one page, plain English, for a reader who is not a software engineer: what was built (one line per piece); what was checked (the comparisons of Steps 2 and 4, the pytest and fixture counts, the gate and signature cases with the past rulings they come from); what was not checked or not built (no model call, no real judge, no case run end to end against a real finding, hill-climbing and the 90 cases not built, the four points for the owner, the counts of findings without position rows); and the reminder that a cleared finding is not a correct value. Append a dated changelog entry to `../docs/agent_changelog.md` (files, new modules and models, test and row counts, what was and was not run). Commit.

- [ ] **Step 6:** A fresh reviewer (Sonnet or Opus, not Fable) reads the whole branch diff against `dev` with the Part 2 spec sections 1 to 3 and this plan. Fix what it finds, each fix with its test, then rerun the pytests and the fixture build (no second full build unless a model changed; if one did, build it selectively and compare again).

- [ ] **Step 7: Stop and report to the owner:** the account's path, the four points for the owner, and that sections 4 and 5 of the Part 2 spec wait for the gap in its section 4.8 and for the owner's decisions of its section 10.

## What this plan does not do

- No agent, judge, model call or paid run; nothing is routed; no batch runner; no decision recorded; no finding cleared.
- No hill-climbing runner, change log, noise calculation or keep-or-revert rule (spec section 4).
- No review document and none of the 90 known-answer cases (spec section 5).
- No run record is committed: the run folders are written only by pytests in temporary folders.
- No full build with a fix applied. The pinned bookkeeping counts (point for the owner 1) are therefore not exercised.
- The gates show that a change did what it declared, not that the declaration was right. A cleared finding is not a correct value.

## Self-review

### Spec coverage

| Spec item | Task |
|---|---|
| 1.1 Tie-break repair, stop on id or pin change | 1 |
| 1.2 Judge rules by check and outcome; kind limit on a judges `fix_recorded` | 2 |
| 1.3 `removed` in `build_test_change` | 2 |
| 1.4 Notes items 6 to 9 | 3 |
| 1.5 Stale corrections keep failing the build | 2 (spec text; behaviour unchanged, ceiling stays 0) |
| 11 Corrections to the main spec | 2 |
| 2.1 Case folder, path guard with refusal test, request allow-list | 6 |
| 2.2 One agent, one context | Part 3 (the retry's session id); nothing to build here |
| 2.3 Fix package form, validator, converter | 7 |
| 2.4 Baseline, trial in its own folder, fund rebuild | 8 |
| 2.5 Gates: one function each, all run, own event row, pass and fail case each, new findings listed | 9, 10 |
| 2.6 Retries and escalation | Part 3 (setting `max_retries` added in 4) |
| 3.1 Signature test: eight functions, yes and no cases, past rulings, threshold a setting | 11 |
| 3.2 Event log: fields, one writer, per-batch file, view, two summaries, completeness test | 5 (completeness test in 8 and 9) |
| 3.3 Harness checks: five checks, error file, no-page variant | 12 |
| 6.1 / 6.2 Sharing rule enforced by storage; judge folder allow-list test | 6, 12 |
| Main spec 3.1 / 3.2 gate meanings | 9, 10 |
| Main spec 5 signature list | 11 |
| Main spec 6 scratch builds | 8 |

### Names and signatures across tasks

- `facts.finding`, `finding_rows`, `changed_fields`, `row_page`, `row_tags`, `field_read`, `location_text`, `finding_locations`, `value_before`, `published_keys`, `published_fair_value`, `field_averages`, `tied_blocks`, `unsure_rules`, `check_schema`: defined in Task 4, used in 6 (case folder), 9 (F4 to F9), 10 (C1, C2, C6), 11 (questions 3 to 8).
- `events.segment`, `write_event`, `read_events`, `missing`, `ClearingError(error_class, detail)`: Task 5; used in 8, 9, 10, 12 (`ClearingError` for `unreadable_answer`).
- `runs.attempt_dir`, `runs.scratch_dir`, `runs.finding_dir_name`: Task 5; used in 8.
- `package.template`, `validate`, `to_changes`, `apply`, `WAREHOUSE_FIELDS`, `GENERATOR_ACTIONS`: Task 7; `template` used in 6 (`form.json`), the rest in 8, 9 (F1, F5), 11 (questions 1 and 2).
- `gates.GateResult`, `gates.run_gates`: Task 9; used in 10.
- `gates_close.quote_is_real`, `quote_is_about_rows`: written in Task 9 (for F9), tested and extended in 10.
- `trial.run_fix_attempt` calls `signature.signature_test(SigContext)` from Task 11 (a stub until then, named the same).
- `settings.load()` keys: `signature_fair_value_share` (11), `f7_size_factor` (9), `c3_read_all_up_to`, `c3_largest`, `c3_random` (6), `max_retries` (Part 3), `fund_value_tolerance` (11), `unsure_rulings` (11).
- `record_decision.judge_checks` returns (check, outcome) pairs after Task 2; its only callers are `validate` and `verify` in the same file (check with a search before changing it).
- Package field names are `correction_field` names (`basis_spread`, `shares_held`; `extracted_industry` is not settable by a line as built, see Task 7's corrected bullet); gates compare in observation field names through `WAREHOUSE_FIELDS`; `value_before.csv` in the case folder uses `correction_field` names, as the package does.
