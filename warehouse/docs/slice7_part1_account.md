# Slice 7, Part 1: account to the owner

2026-12-17. Branch `warehouse-slice-7`. Written for a reader who is not a software engineer. Rulings and deferred points are in
`slice7_part1_notes.md`.

**Read this first.** Equal values show only that nothing moved. They do not show that the values are right. No finding was cleared,
no decision was recorded, no model was called, nothing was sent to production. "All findings cleared" would not mean "data
correct" either: no check sees a wrong value that the filing also shows, or errors that offset.

## What Part 1 built

1. **A one-fund build.** One command builds the warehouse for one fund in its own folder, never touching the real database. Plus a
   tool that lists which rows differ between two builds.
2. **The warehouse's own corrections.** 4,126 corrections copied from production, plus 285 from the wrapper copies, 4,411 loaded
   (and 13 rules), now in `warehouse/corrections/`. The build no longer reads production's correction files. A frozen list of the
   copied ids (`_copied_ids.txt`, its hash pinned by a test) makes the loader refuse an added or edited copied row; only new
   corrections labelled `warehouse` can be added. Production drift is **not** checked by the build: run
   `scripts/corrections_copy.py check` by hand.
3. **One way to find a row.** Every correction finds its row by filing and context. The old route through production's holdings is gone.
4. **Old value required.** A new correction must state the value it replaces. If the warehouse reads something else, the correction
   is rejected and becomes a finding.
5. **A seat for judges in the ledger.** Only for a check that has been switched on; the list of switched-on checks is empty.
6. **Build history and input pins.** After each full build one small file goes to `warehouse/build_history/`. A pin check stops a batch
   if a file outside `warehouse/` changed during it (1,035 files pinned).

One change outside `warehouse/`: the repository's `.gitattributes` now marks the two corrections folders `-text`, so line endings
cannot alter a correction's id.

## Time per fund

Apollo after Part 1: about 403 seconds (load 0.5, seed 33.2, run 175.7, test 193.3). The full build for five funds took 1,598
seconds (26 minutes 38 seconds). One fund takes roughly a quarter to a third of the full build (earlier one-fund builds: 6 to 11
minutes, depending on what else ran).

## What the copy and the re-key changed

Against the build before Part 1: 26 tables differ plus 3 new ones, out of 323 (`docs/slice7_before_after_output.txt`, script
`docs/slice7_before_after.py`). Each difference is explained.

- **Values:** 0 differing rows in the main observation table (2,041,088 rows) once the correction-id columns are set aside. The
  published tables (`wh_fact_observation`, `fact_observation`, `fact_fund_period`) are identical in every column.
- **70 rows change: 69 re-keyed, 1 now finds no row.** The 69 got new ids because their key changed. The 70th (Blue Owl, a share
  count, 2026-03-31) was "ambiguous" and is now "not found"; same correction, same outcome (rejected). Its finding id changed
  (`...22dcd69bc5bb534f` to `...89d63707816651d9`). Findings: 439 before, 439 after, all open, 0 decisions. A second finding (HPS,
  deferred field) kept its id but its text changed.
- **Outcomes** of corrections (rows of `int_correction_application`, 4,414), before and after: applied 1,766; deferred 1,352;
  no effect 1,286; failed 7; rejected 3.
- Two new tables state each correction's old value, and one (empty) lists the judges' checks.

Two limits moved by one, both owner-approved and both that one correction: corrections finding no row (0 to 1) and the rejected
"target not found" outcome (0 to 1). No other limit, pin or test was loosened.

## Checks run

- Full `dbt build`: 2,756 pass, 2 warnings, 0 errors. Pin check afterwards: "no input changed".
- After the final fix wave: `warehouse/pytests` 875 passed; CI fixture build passed (2,089 pass, 1 warning, 0 errors).
- Apollo one-fund build against its earlier one-fund build: only the correction-id changes above.

## What was not checked or not done

- The copied corrections were **not checked against the filings**. The copy shows only that the warehouse gives the same values.
- A one-fund build does not equal the same fund in the full build (three groups of models read across funds). Part 2 gates must
  compare a one-fund build with a one-fund build of the same fund. Only Apollo was built twice.
- Judges, gates, the 90 cases and the agent loop are Parts 2 and 3: not built.
- No production test, rebuild, `diff_outputs.py` or frontend build was run (warehouse-only rule).
- The build-history file names commit `88e09851`. A production wrapper outside `warehouse/` carried an uncommitted change of yours;
  the build used it and the pin file holds its hash, but the commit field does not show it.
