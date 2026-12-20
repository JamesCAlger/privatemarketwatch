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

## What was checked

- **Full build (build):** 2,787 pass, 2 warnings (the two known block warnings), 0 errors, 1,904 seconds. Input pins afterwards: "no input changed". Build history: `build_history/2026-12-20T123731.json`;
  `build_test_change` against the 2026-12-17 build: 0 rows (no test started or stopped failing; none removed).
- **Against the build before Part 2** (`target/slice7p2_before.duckdb`): 326 tables compared, 4 differ, each expected: three new
  tables (`ledger_finding_row`, `int_finding_row_older`, `int_position_value_before`) and `ledger_judge_check` (new column; 0 rows).
  Equal: every finding id (439 findings: 366 with rows, 9,662 rows; 73 without), `int_observation_field`, `wh_fact_observation`,
  `fact_observation`, `fact_fund_period`. Equal values show only that nothing moved, not that values are right.
- **Tests:** `warehouse/pytests` 1,801 passed (22 minutes). CI fixture build passed (2,122 pass, 1 known warning, 0 errors; the
  38 queries of the facts module all run against it).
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
2. **The gates are necessary, not sufficient.** A confident wrong closure that quotes a real 2-character fragment passes all six
   closure gates. Four tightenings are candidates (quote from the printed row only; quote holds the field's printed text; each
   read row's note holds a fragment of that row; a higher quote minimum). Recommended: measure each on the 90 cases first.
3. **50 findings can never close automatically** (ledger): 8 with rows but no location to quote, 42 disposable with no rows.
   12 more have no printed-row location. They go to you.
4. **73 findings without position rows** always go to you (block 23, concept set changed 16, equity shares 12, side observation
   11, page total row 10, correction not applied 1).
5. **Signature question 5 gap.** Where one cell prints both rates ("11.00% (12.50% PIK)"), an all-in rate set from the PIK rate
   passes without you. A test pins the gap. Fix needs your ruling: match the number at the field's own place in the cell.
6. **Question 4 keeps the older loose match.** It errs towards asking you; tightening it would stop asking in some cases, so it
   waits for you.
7. **Question 3 now follows decision 23** (told, not asked): half the last printed digit, not scaled up; dates not read as amounts.
8. **Widened guard (Task 4).** A test now allows a second reader, `int_position_value_before`. Needs your yes; otherwise that
   model must work without the read (60 positions, 274 values).
9. **Two rows' label (Task 3).** Two corrections on non-position rows read `applied` in one model and `rejected` in another.
   Recommended: yes, add `rejected|target_not_position` to the accepted list.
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
16. Smaller: a test failing in both builds with a larger count is evidence only, not an F3 failure; broken event-log lines show
    in a view, not as a build warning; an attempt cannot replace a stale warehouse correction; `int_correction_value_before`
    shows the dollar principal as the value before for 202 `principal_fx_status` targets (pre-existing; recommended: null it).

## For Part 3

The batch runner must record "finding not in baseline", treat a failed baseline as blocking its fund, never follow a junction
when cleaning scratch, and stop on any broken event-log line.
