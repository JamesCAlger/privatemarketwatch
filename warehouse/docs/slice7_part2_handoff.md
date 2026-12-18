# Slice 7 Part 2: handoff (paused 2026-12-18 on the owner's instruction)

Read this first, then the ledger. Nothing is running. Nothing is pushed.

## Where things are

- Worktree `.claude/worktrees/warehouse-dbt`, branch `warehouse-slice-7-part2`, cut from `dev` at 0d516a1a. Local only.
- Spec: `warehouse/docs/2026-12-18-slice-7-part2-spec.md`. Plan (13 tasks, spec sections 1 to 3): `warehouse/docs/2026-12-18-slice-7-part2-plan.md`.
- Ledger with every ruling, deferred minor and parked finding: `.superpowers/sdd/2026-12-18-slice-7-part2-plan/progress.md`
  (git-ignored, on disk). Task briefs, reports and review diffs are in the same folder.
- Reference database for every comparison: `warehouse/target/slice7p2_before.duckdb` (never write to it).
- Method: superpowers:subagent-driven-development. One implementer per task (Sonnet or Opus, never Fable, never a fork),
  a review after each, fix rounds, then a whole-branch review on Opus.

## Task state

| Task | State | Commits |
|---|---|---|
| 1 Tie-break repair | complete, reviewed | 6cb72cba |
| 2 Ledger carry-overs, spec corrections | complete, reviewed, 1 parked | 8a97a7c3, c6ef687a, 258c32ce |
| 3 Notes items 6 to 9 | complete, reviewed | a54d3a25, faee9cbf |
| 4 Facts the gates read | complete, reviewed | 90d7d562, 7ab87f71 |
| 5 Event log, run record | built and reviewed (1a4d5d6a); FIX ROUND 1 INTERRUPTED | WIP 89aeb69c |
| 6 Case folder, guard, requests | INTERRUPTED early | WIP d290dd7c |
| 7 to 13 | not started | |

## The two WIP commits (unreviewed, not tested as a whole)

Both agents were stopped mid-work. Their files were committed as WIP so nothing is lost. The split between the two commits
is by file name and may be imperfect (`facts.py`, `pytests/clearing_db.py`, `test_clearing_facts.py` went into the Task 6
commit; `docs/MODEL_MAP.md` into the Task 5 one).

State measured after the pause: `pytest pytests -k clearing` gives 81 passed. NOT run on this state: the whole pytests
folder, `dbt parse`, any dbt build, the fixture build, the model map check.

**Task 5 fix round 1 (89aeb69c).** The review findings it must close are in the ledger and in the dispatch below.
To resume: read the "Fix round 1" need list, read the diff `git diff 1a4d5d6a 89aeb69c -- warehouse` restricted to the
event files, finish what is missing, run the whole pytests folder, `dbt parse`, the fixture build, the model map, then a
scoped re-review. Findings:
1. Lock creation on Windows can raise PermissionError: catch it in the retry loop (test with concurrent writers).
2. Stale lock recovery (pid and creation time in the lock; takeover recorded).
3. A partial line must not corrupt the next event; `read_events` must not raise on a broken line; the view must tolerate
   it AND a count of broken lines must be visible.
4. A write failure inside `segment()`'s except block must not replace the original exception; clashing extra keys give a
   clear ValueError.
5. Durations from a monotonic clock; a clock step must not lose the row.
Minors: refuse waiting > elapsed; unmeasured waiting is null, not 0; refuse negative or non-numeric tokens and cost, and
cost without a served model; deterministic tie-break in the finding summary; the fixture expectation also checks tokens,
working seconds and model columns; `runs.py` refuses Windows reserved names and a trailing dot or space; decide whether the
fixture's baseline_build row carries a finding id; explain why the fixture build passed with the views moved aside.

**Task 6 (d290dd7c).** Stopped while writing tests. Simplest path: read the brief
(`.superpowers/sdd/2026-12-18-slice-7-part2-plan/task-6-brief.md`), look at what the WIP holds, and either continue it or
redo the task. Facts the brief does not know: `facts.value_before` returns no key where the value cannot be known; 73 of
439 open findings have no position rows and the case folder must still build for them; `int_footnote_printed.label` is an
integer; any new query goes into `facts.py` with the CI contract step.

To discard instead of resuming: `git reset --hard 1a4d5d6a` on this branch drops both WIP commits (ask the owner first).

## Carry into later dispatches

- `compare_builds.py --ignore example summary checks_confirming checks_contradicting checks_contradicting_small label_changed_by`
  (the plan's shorter names are wrong). Expected to differ from the reference: `ledger_judge_check`, `ledger_finding_row`,
  `int_finding_row_older`, `int_position_value_before`, plus the event views.
- Seed `ledger_judge_check` changed columns: `.\dbt.ps1 seed --full-refresh --select ledger_judge_check` once before the
  full build of Task 13.
- Every implementer must run the WHOLE `pytests` folder before committing (Task 3 did not and broke three tests).
- Agents keep sending bare `python -` by mistake and moving builds to the background; say both rules in every dispatch.
- Known build warnings, not defects: `baseline_int_block_no_membership`, `baseline_int_block_layout_not_described`.

## Waiting for the owner

1. **Widened guard (Task 4).** `test_correction_value_before_reads_no_production_and_makes_no_loop` now allows a second
   reader, `int_position_value_before`. Reviewer: as tight as it can be. Needs the owner's yes; otherwise that model must
   work without the read.
2. **Two rows' label (Task 3).** Two corrections aimed at non-position rows read `applied` in `int_correction_name` while
   the application stage rejects them. Making them agree needs `rejected|target_not_position` added to an accepted-values
   list. Recommended: yes.
3. **Pins move when corrections apply** (before Part 3's first batch). Recommended: pin the copied store only; warehouse
   corrections get their own measured lines.
4. **Citations name a schedule row, footnote or text block, not a printed page.** Confirm before Part 3.
5. **73 findings without position rows** always go to the owner (block 23, concept_set_changed 16, equity_shares 12,
   side_observation 11, page_total_row 10, correction_not_applied 1).
6. **Parked from Task 2:** the build test for a judges fix looks up the finding kind on the live finding, so a hand-written
   wrong-kind line passes once its fix works. Repair before Part 3 records decisions (take the kind from the check).
7. Spec section 4.8 (no train set for the whole-loop test) before any hill-climbing.

## Not run at any point

No production test, rebuild, semantic diff or frontend build (warehouse-only work). No full dbt build on this branch yet:
Task 13 runs the one full build. No model call, no paid run. Equal values in a comparison show only that nothing moved.
