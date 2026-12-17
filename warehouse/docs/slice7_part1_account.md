# Slice 7, Part 1: account to the owner

2026-12-17. Branch `warehouse-slice-7`. Written for a reader who is not a software engineer. Every number comes from a run named in
the last section.

**Read this first.** Equal values show only that nothing moved. They do not show that the values are right. No finding was cleared,
no decision was recorded, no model was called, nothing was sent to production.

## What now exists and what it is for

1. **A one-fund build.** One command builds the warehouse for one fund in its own folder, never touching the real database. It is
   what the later fix loop will test a change on. Plus a tool that lists which rows differ between two builds.
2. **The warehouse's own corrections.** The 4,411 single-row corrections (and 13 rules) that used to be read from production's files
   are now copied into `warehouse/corrections/`, once. The warehouse no longer reads production's correction files. A check tells you
   when production's files change later; nothing is taken over by itself.
3. **One way to find a row.** Every correction now finds its row by filing and context. The old route through production's holdings
   is gone (that route was the last place the text models could reach production data).
4. **Old value required.** A new correction must state the value it replaces. If the warehouse reads something else, the correction
   is rejected and becomes a finding. This protects against a correction written for a value that has since moved.
5. **A seat for judges in the ledger.** The ledger can now record that a decision was made by judges, but only for a check that
   has been switched on. The list of switched-on checks is empty, so this does nothing yet.
6. **Build history and input pins.** After each full build one small file is written to `warehouse/build_history/` (time, commit,
   inputs, test totals, every test that did not pass). A view lists what changed between two builds. A pin check stops a batch if
   a file outside `warehouse/` changed during it. 1,035 input files are pinned.

## Time per fund

From Task 1 (five one-fund builds, load + seed + run + test): 6 to 11 minutes each, depending on what else ran on the machine.
Re-run today for Apollo after Part 1: load 0.5 s, seed 33.2 s, run 175.7 s, test 193.3 s, about 403 seconds. The full five-fund build
took 1,598 seconds (26 minutes 38 seconds). So one fund is about a quarter of the full build, not a fifth.

## What the copy and the re-key changed

Compared with the build taken before Part 1 (`target/slice7_before.duckdb`), 29 tables differ out of 323; each was explained
(`docs/slice7_before_after_output.txt`, script `docs/slice7_before_after.py`):

- **Values:** 0 differing rows in the main observation table (2,041,088 rows) once the columns that hold correction ids are set
  aside. The published warehouse values (63,784 rows of `wh_fact_observation`, also `fact_observation` and `fact_fund_period`)
  are identical in every column.
- **Ids:** corrections got new ids because their key changed (69 corrections re-keyed: 67 that went through production's holdings and
  the 3 keyed by a production row id, less one that now finds no row; the store files changed by 69 rows in, 69 out). Tables that carry an id
  show differences only in those id columns.
- **One correction finds no row** (Blue Owl, a share count, 2026-03-31). Before it was "ambiguous"; now it is "not found". It is the same
  correction and the same outcome (rejected). Its finding id was replaced:
  `int_correction_not_applied_finding:22dcd69bc5bb534f` became `89d63707816651d9`. This is the only change to the set of finding ids
  (439 before, 439 after). A second finding (HPS, deferred field) kept its id, but its text and hash changed because three of its corrections were re-keyed.
- **Outcomes** of corrections are the same before and after: applied 1,766, deferred 1,352, no effect 1,286, failed 7, rejected 3.
- **Ledger:** 439 findings, all open, 0 decisions.
- New tables: two that state each correction's old value, and the (empty) judge list. Four tables gained a column for the old value.

The owner approved two limits that had to move by one: the count of corrections that find no row (0 to 1) and the rejected
"target not found" outcome (0 to 1). Both are that one correction. No other limit, pin or test was loosened.

## Checks run

- Full `dbt build`: 2,756 pass, 2 warnings, 0 errors, of 2,758. The two warnings are the usual ones (block membership 2 rows, block layout 1 row).
- Pin check after it: "no input changed". History file recorded; `build_test_change` returns no rows (it is the first file).
- `warehouse/pytests`: 866 passed. CI fixture build: passed (2,089 pass, 1 warning, 0 errors).
- One-fund build (Apollo) against the earlier Apollo one-fund build: only the correction-id changes above; same 130 test errors and 5 warnings
  (pinned counts for five funds, expected in any one-fund build). Against the new full build: only the models already named in
  `docs/slice7_one_fund_build.md` differ (read across funds, report dates, tie and order choices).

## What is not checked or not done

- The copied corrections were **not checked against the filings**. The copy shows only that the warehouse gives the same values as before.
- The one-fund comparison with the full build is not exact. Three groups differ by design (spec section 6 corrected). Part 2 gates must
  compare a one-fund build with a one-fund build of the same fund. Only Apollo was built twice; the other four once.
- Judges, gates, the 90 cases, the agent loop: not built (Parts 2 and 3).
- Production was not touched and no production test, rebuild or diff was run, as agreed for warehouse-only work.
- The history file names commit `88e09851`, the clean state when the build ran. A production wrapper outside `warehouse/`
  (`data/overrides/bdc_xbrl_wrappers/0001287750.json`) carried an uncommitted change of yours; the build used it and the pin file
  holds its hash, but the commit field does not show it.

## Open and deferred points

- Part 2: tie-breaks in `check_draft_finding` and `int_concept_set_changed_detail`, and an order in `int_text_proposal_verdict`, so
  example text and one list no longer depend on the fund set (progress.md, Task 1).
- Minor, deferred: `_finish` writes timing before the try; no recorded check that the copy drift view fails on an edited, added or
  removed file; `_production_ids.txt` not covered by the drift view; retired rule files left out of the copy without a printout; the
  "(undecided)" text for a class correction not in the loader docstring; judge_checks raises TypeError on a stored `at` that is not text;
  a build that fails the same way twice gives no rows in the view; README says pin check exits 1 where an empty pattern exits 2;
  the Task 3 fixture lost its agent_b2 correction; `corrections_rekey.py` rerun message.
- The reference database holds 14 stale tables no model builds; they show as "missing" in a comparison and are not differences.

## Rulings made during Part 1 (controller, owner)

- Owner: pin `correction_target_max.not_found` 0 to 1; limit `correction_outcome_max "rejected|target_not_found"` 0 to 1.
- Reference database taken after the side observation `1a24f7835b3dcb41` entered the ledger.
- Task 1 group C (ties) stands deferred to Part 2; Task 3 removed the guard's second exception too; Task 4: value before reads the contexts
  that are not filed positions by its own model, and states the warehouse reading before corrections (not the filed input);
  Task 5: a bad judge line stops the build with an error; Task 6: pins also take the loader's inputs outside `warehouse/`, failed
  models appear in the history view (`not_run`, `run_again`); every task that adds or removes a model regenerates the model map.

## Runs behind the numbers

Full build log `logs/slice7_full_build.utf8.log`; compare `target/slice7_t7/` (compare_raw.txt, before_after.txt, pytests.log, fixture.log,
apollo_build.log, apollo_vs_base.txt, apollo_vs_full.txt); history `build_history/2026-12-17T223624.json`.
