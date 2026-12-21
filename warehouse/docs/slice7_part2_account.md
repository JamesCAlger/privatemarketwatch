# Slice 7, Part 2: account to the owner

2026-12-20. Branch `warehouse-slice-7-part2`. Written for a reader who is not a software engineer. Every ruling and deferred
point is in the ledger, `.superpowers/sdd/2026-12-18-slice-7-part2-plan/progress.md`. Counts marked (build) come from the
full build of 2026-12-20; counts marked (ledger) come from measurements recorded there during the tasks.

**Read this first.** Part 2 built the plain-code parts of the clearing loop. No model was called. No real judge was run. No
case was run end to end against a real finding. No finding was cleared and no decision was recorded. The gates show that a
change did what it declared, not that the declaration was right. **A cleared finding is not a correct value.**

## What Part 2 built

1. **Repairs from Part 1.** A tie-break that made finding text depend on row order; judge rules by check and outcome;
   notes items 6 to 9 (a stale correction with a lower id no longer hides a valid one).
2. **Facts.** One module holds every question the loop asks a build database. Two new tables list each finding's rows
   (`ledger_finding_row`) and each position's value before a fix (`int_position_value_before`).
3. **Event log.** One line per step of an attempt, one writer, a view that reads it.
4. **Case folder, path guard, requests.** What the investigating agent may see for one finding, a guard that keeps it inside
   that folder, and an allow-list for asking for more.
5. **Fix package.** The one file the agent writes: its form, a validator, and a converter to warehouse corrections.
6. **Trial.** A one-fund baseline build and a trial build per attempt, both from copies of the corrections, never the repository.
7. **Gates.** Nine fix gates (F1 to F9) and six closure gates (C1 to C6). Each is its own function, each has a pass case and a
   fail case, and all run even after one fails.
8. **Signature test.** Eight yes/no questions. Any yes sends the package to you. A question that could not measure its input
   answers yes.
9. **Judge-test harness.** A judge's case folder (allow-list, no answer in it) and the scoring, with checks so a harness bug
   cannot make judges look better than they are. The judge itself is a plain function in the tests; no model.
10. **Final review fixes (2026-12-20).** Each one makes a gate or check stricter; none lets through anything it refused before.
   - Gate F3 now fails when a test that fails in both builds fails on more rows in the trial. Before, that was only noted. A
     count that cannot be read also fails F3.
   - Gate F4 now fails when the finding disappears but another finding of the same check, already there before, picks up one of
     its rows (the problem moved to a neighbour).
   - Gate F7 no longer passes when a changed number field could not be size-checked (too few other dates, no report date). It
     then reads "not applicable", which never counts as a pass.
   - Gate C3 needs the batch id and always draws the rows again; without it C3 fails.
   - The judge seed `ledger_judge_check` allows one line per check and outcome again, so a check switched off stays off.
   - The scoring check now also recounts the top-level figures (usable or not, judges, cases, incomplete runs).
   - A uniqueness test on `int_position_value_before`.

## What was checked

- **Full build (build):** 2,787 pass, 2 warnings (the two known block warnings), 0 errors, 1,904 seconds. Input pins afterwards: "no input changed". Build history: `build_history/2026-12-20T123731.json`;
  `build_test_change` against the 2026-12-17 build: 0 rows (no test started or stopped failing; none removed).
- **What that build is.** Its record names the code as `b8a839ae+uncommitted`, not the branch's final commit. Two things were
  uncommitted while it ran: documents edited during the build, and a change to the Ares production wrapper
  (`data/overrides/bdc_xbrl_wrappers/0001287750.json`) that sits in this worktree and is not this branch's work. The build read
  that wrapper. No model, macro, test or seed differed from the commit.
- **After that build,** the final review fix wave (item 10 above) changed gate code and added tests. It was checked by the
  pytests, small dbt builds of the changed seed and model, and the CI fixture build, not by a second full build.
- **Against the build before Part 2** (`target/slice7p2_before.duckdb`): 326 tables compared, 4 differ, each expected: three new
  tables (`ledger_finding_row`, `int_finding_row_older`, `int_position_value_before`) and `ledger_judge_check` (new column; 0 rows).
  Equal: every finding id (439 findings: 366 with rows, 9,662 rows; 73 without), `int_observation_field`, `wh_fact_observation`,
  `fact_observation`, `fact_fund_period`. Equal values show only that nothing moved, not that values are right.
- **Tests:** at the full build, `warehouse/pytests` 1,801 passed (22 minutes) and the CI fixture build passed (2,122 pass, 1
  known warning, 0 errors; the 38 queries of the facts module all run against it). After the fix wave: 1,836 passed (24
  minutes; 35 new); fixture build passed (2,124 pass, 1 known warning, 0 errors: the two new uniqueness tests; 38 queries);
  selective build of the changed seed and model 34 pass; dbt parse and the model map clean.
- **One-fund build (Apollo):** 387 seconds (load 0.5, seed 28.6, run 172.4, test 185.4); 130 failing tests and 5 warnings, the
  same counts as Part 1 (five-fund pins fail on one fund by design). Against the full build only the models that read across
  funds differ (groups A and B of `slice7_one_fund_build.md`); no tie or order difference is left (group C is gone). It wrote
  nothing outside its scratch folder: none of the files gate F2 locks changed, so F2 would not fail a trial for that reason.
- **Cases from past rulings** in the signature tests: the all-in rate set from the PIK rate (R2a/R3a) needs you (question 5);
  a principal emptied (R1/R4) needs you (question 4); reading a spread column that one fund prints needs no signature.

## What was not checked or not built

- No model call, no paid run, no real judge. No case run end to end against a real finding.
- The 90 known-answer cases and hill-climbing (spec sections 4 and 5) are not built.
- No trial with a real package. So two things are untested: whether a wrapper change in a trial trips a hash-pinned test (gate F3
  would then fail every package with a rule entry), and real F3, F5, F7 behaviour on a full fund build.
- No production test, rebuild, `diff_outputs.py` or frontend build (warehouse-only rule).

## Points waiting for you

1. **Gate F5 fails correct fixes on 9 of 13 fields** (ledger): cost, principal (three fields), both currencies, FX rate (a linked
   row's status moves), all-in rate, PIK rate, rate kind (a derived leg moves); maturity where the page gave month only. Only fair
   value, shares and spread pass. Four options. Recommended: option 1, a fixed tested list of linked keys whose status may move
   with the declared key, status only, same row.
   **Ruled 2026-12-21 (option 1) and built.** The list holds three pairs, each both ways round: principal and its currency,
   cost and its currency, dollar principal and its FX rate. Measured on the 2026-12-20 build: on every applied correction of
   these six fields (13 to 290 per field) the other side of the pair moved in status only, with the same new status, unless it
   had its own correction. A linked move must be on the same row, status only, with the declared field's new status;
   anything else still fails. So six fields now pass F5 when correct. Still failing, and going to you: the all-in rate,
   PIK rate and rate kind (other rate legs move in value; not ruled), and a maturity fix where the page gave a month (the
   precision moves from month to day, a move in value; 24,396 page maturities are month-precision). No maturity
   correction is applied in today's stores, so that last point comes from the model code, not from a measured case.
2. **The gates are necessary, not sufficient.** A confident wrong closure that quotes a real 2-character fragment passes all six
   closure gates. Four tightenings are candidates (quote from the printed row only; quote holds the field's printed text; each
   read row's note holds a fragment of that row; a higher quote minimum). Recommended: measure each on the 90 cases first.
3. **50 findings can never close automatically** (ledger): 8 with rows but no location to quote, 42 disposable with no rows.
   12 more have no printed-row location. They go to you.
4. **73 findings without position rows** always go to you (block 23, concept set changed 16, equity shares 12, side observation
   11, page total row 10, correction not applied 1). The 42 findings with no rows in item 3 are among these 73. Do not add
   items 3 and 4 together.
5. **Signature question 5 gap.** Where one cell prints both rates ("11.00% (12.50% PIK)"), an all-in rate set from the PIK rate
   passes without you. A test pins the gap. Fix needs your ruling: match the number at the field's own place in the cell.
   **Ruled 2026-12-21 and built.** Question 5 now reads only the number at the field's own place: the number its filed value
   reads as (filed 0.11 is the printed 11.00). That case now comes to you; the test was rewritten to that result. Setting
   the all-in rate to 11.0 from the same cell still answers no (new test). Where the own place cannot be found (no filed
   value, or no number it reads as, in a cell with two or more numbers), the answer is yes. This can also add yes answers
   on other cells that print two numbers (for example a spread and a floor) when the filed value does not match either; it
   never turns a yes into a no.
6. **Question 4 keeps the older loose match.** It errs towards asking you; tightening it would stop asking in some cases, so it
   waits for you.
7. **Question 3 now follows decision 23** (told, not asked): half the last printed digit, not scaled up; dates not read as amounts.
8. **Widened guard (Task 4).** A test now allows a second reader, `int_position_value_before`. Needs your yes; otherwise that
   model must work without the read (60 positions, 274 values).
9. **Two rows' label (Task 3).** Two corrections on non-position rows read `applied` in one model and `rejected` in another.
   Recommended: yes, add `rejected|target_not_position` to the accepted list. That widens a test. No wrong case it would let
   through was measured: the ledger records only these 2 rows. Not checked: whether a correction on a real position could be
   wrongly given this label; after the widening, that test would no longer catch it.
   **Ruled 2026-12-21 and built.** The name model now gives a correction whose target is not a position the label
   `rejected|target_not_position` first, as the other models do, and the accepted list holds that label (nothing else was
   widened). On the 2026-12-20 build plus a rebuild of that one model: the 2 rows moved from applied to that label; the
   name model and the application model now agree on every row (629 of 629). The gap noted above is closed by a new test
   (`int_correction_name_target_not_position_off_position`): it fails if a correction on a real position gets this label,
   or if one on a non-position does not.
10. **Pins move when corrections apply** (before Part 3's first batch). Recommended: pin the copied store only; warehouse
    corrections get their own measured lines.
11. **Citations name a schedule row, footnote or text block, not a printed page.** Confirm before Part 3.
12. **Parked from Task 2.** The build test for a judge's fix takes the finding's kind from the live finding, so a hand-written
    wrong-kind line passes once its fix works. Recommended: take the kind from the check, before Part 3 records decisions.
13. **Spec section 4.8:** no train set for the whole-loop test. Needed before any hill-climbing.
14. **Class, name and industry fields cannot be fixed by a correction line** (no value before is given for them); such fixes go
    to you as code changes.
15. **Judge harness:** error rows sit in `raw.jsonl` as well as `errors.jsonl` (a check keeps them equal); whether a gap between
    the unscored rates of wrong and right cases makes a run unusable (scores now also report the pessimistic bound); whether the
    judge should see the text plain code reads at the cited place instead of the agent's quote; Part 3 must give cases opaque ids.
16. Smaller: broken event-log lines show in a view, not as a build warning.
17. **The fund rebuild checks less than each trial did** (final review I4). After the trials, all kept packages of a fund are
    built together once, and only gates F3, F4 and F5 run, with F5 looking only at each package's own fields. F6, F7, F8 and
    the signature test do not run again. Two packages that each pass alone can together change something nothing checked
    (for example, two small moves that break a total, or several packages each under the 5 pct size limit). Recommended: the
    rebuild's changed fields must be among those the kept packages changed in their own trials, and the tie gate F8 runs once
    over the whole rebuild; otherwise the last package is taken out. To be built with the Part 3 batch runner. Nothing calls
    the rebuild yet.
18. **The scoring check only compares the score files with each other** (Task 12). Someone who rewrites all three files
    together (the raw answers, their hash and the counts) passes it. Recommended: record the raw file's hash and the intended
    number of runs outside those files, in the batch event log or a committed run record, in Part 3.
19. **The case-folder CSV files are UTF-8, not ASCII** (Task 6 ruling). Escaping would change printed text the agent must quote
    exactly. Every reader must open them as UTF-8; a reader that assumes ASCII or cp1252 misreads 314 observation rows.
20. **A test was narrowed in Task 7.** `int_position_value_before_equals_correction` now compares only fields that have a layer
    field, the same rule as the model. It no longer compares the 202 `principal_fx_status` correction targets. Why: both
    models stated the dollar principal under that field, so the test passed on a wrong value; the model now gives that field no
    row, and a new test requires exactly that. The reviewer judged it does not hide anything; you were told at the time.
    Since item 22 was built (2026-12-21) the test compares those 202 targets again.
21. **No path of the loop can retire a stale warehouse correction.** An attempt cannot replace one, and a stale correction
    fails the full build. You decide how stale ones are retired.
22. **Wrong value before for 202 `principal_fx_status` targets** (pre-existing, outside Part 2). `int_correction_value_before`
    states the dollar principal as their value before. They all end `deferred|no_companion_column`, so the expected-value check
    never runs on them. Recommended: null it and widen the new test to cover it.
    **Ruled 2026-12-21 and built.** `int_correction_value_before` now states no value (empty) for a target whose field has no
    layer field; on the 2026-12-20 build plus a rebuild of that one model, that is exactly the 202 `principal_fx_status`
    targets and nothing else. Tests: the Task 7 test (`int_position_value_before_fields_have_a_layer_field`) now also fails if
    `int_correction_value_before` states a value for such a target; the test narrowed in item 20
    (`int_position_value_before_equals_correction`) compares these 202 targets again (both models now give no value); a new
    unit-test case shows the old wrong value is gone. One test had to change with the ruling: the plain "value before is never
    empty" test on `int_correction_value_before` became `int_correction_value_before_not_null_where_layered`, which still
    requires a value on every other target. Nothing downstream moves: the screen never compares these 202 (they have no column
    to set), and all 202 still end `deferred|no_companion_column` (106 and 96 in the two copied stores).

23. **The decision recorder does not yet refuse a repeated judge line** (re-review of the final fixes). The new build test
    refuses two lines for one check and outcome. `record_decision.py` reads the seed file directly and would let the later
    line switch a check back on before any build runs the test. No path today: the seed is empty. Must be closed before you
    add the first seed line or Part 3 records a judge decision.
24. **The judge seed now allows one line per check and outcome.** A second, dated line for the same pair is refused. If you
    want dated lines (switch a check off from a date, on again later), say so and the test changes with your approval.
25. **Gate F4 does not catch a problem that moves to a different check.** It catches a move into a finding of the same check.
    A finding that appears under another check is listed for the judges, not failed (spec 2.5). Nothing ties a fix line to
    the finding's own rows either. Recommended: decide with the F5 options of item 1.
26. **Gate F3 can block a whole fund.** A test that errors or is skipped in both builds has no count, so F3 fails every trial
    of that fund. This is the safe direction. Today's one-fund builds hold no such test (final fix report).

## For Part 3

The batch runner must record "finding not in baseline", treat a failed baseline as blocking its fund, never follow a junction
when cleaning scratch, and stop on any broken event-log line. Also:

- **First task:** the parked Task 2 item (item 12): take a judge fix's kind from the check, before any decision is recorded.
- **Before the first agent run:** the repository check must use the worktree root (today the main checkout counts as "outside
  the repository", so case and judge folders could land in a tree agents start in); refuse control characters (`\x7f`,
  Unicode format characters) in paths.
- **Before the first batch:** a fund with no corrections file must not crash the apply (FileNotFoundError today); one filing
  with no report date must not block every package of its fund.
- **Before judge cases are built:** scoring must refuse a case whose origin and truth do not fit together (for example planted
  and right).
- An error raised by the path guard counts as a refusal.
- The agent must not be able to reach `target/scratch`.
- The case folder and the attempt use the same batch id and settings.
- A missing signature result on a form error means "not accepted".
- Record the raw judge file's hash and the intended runs outside the score files (item 18).
- Build the rebuild check of item 17.
- Waiting, as the final review triaged them: Task 1 (reversed tie pair, separator); `removed()` sees only kept tests (Task 2);
  Task 3 false-positive cases and notes wording; Task 4 duplicated base query and circular size test; Task 5 lock edge cases
  and a retry that duplicates a row; Task 8 runner policies; Task 9 F1 file check, null-date norm, a test present only in the
  trial; Task 10 C2 minors; Task 11 "Mar 4500" read as a date; Task 12 partial write, `change_from_package`; build code
  outside the locked files (`readings_loader`, `one_fund_build.py`, `input_pins.py`); a wrapper rule's tolerance not counted
  by signature question 1. Dropped: Task 2 file-name minors, Task 6 hard links and Grep glob null.
