# Slice 7, Part 1: notes (moved out of the account)

2026-12-17. Branch `warehouse-slice-7`. The account is `slice7_part1_account.md`; this file holds what it left out.

## Rulings made during Part 1 (controller, owner)

- Owner: pin `correction_target_max.not_found` 0 to 1; limit `correction_outcome_max "rejected|target_not_found"` 0 to 1.
- Reference database taken after the side observation `1a24f7835b3dcb41` entered the ledger.
- Task 1 group C (ties) stands deferred to Part 2. Task 3 removed the guard's second exception too.
- Task 4: value before reads the contexts that are not filed positions by its own model, and states the warehouse reading before
  corrections (not the filed input).
- Task 5: a bad judge line stops the build with an error.
- Task 6: pins also take the loader's inputs outside `warehouse/`; failed models appear in the history view (`not_run`, `run_again`);
  every task that adds or removes a model regenerates the model map.

## Minor, deferred

- The store drift view does not cover `_production_ids.txt` or the new `_copied_ids.txt` (adding them would change the loaded output).
- No recorded check that the drift view fails on an edited, added or removed file.
- Retired rule files are left out of the copy without a printout.
- The "(undecided)" text for a class correction is not in the loader docstring.
- `judge_checks` raises TypeError on a stored `at` that is not text.
- A build that fails the same way twice gives no rows in the history view.
- The Task 3 fixture lost its agent_b2 correction.
- The reference database holds 14 stale tables no model builds; they show as "missing" in a comparison and are not differences.

## For Part 2

1. `correction_outcome_max "rejected|expected_value_differs": 0` fails the build rather than raising a finding. Changing it needs the owner.
2. DONE (8a97a7c3). Judge rules are per check; the spec says per type (check and outcome). A judge's `fix_recorded` is not limited by finding kind.
   Settle both before any seed line is written.
3. DONE (c6ef687a). A failing test deleted between two builds reads `stopped` in `build_test_change`. Record the set of test ids per build and add a
   `removed` change.
4. Agents must state the old value the way `int_correction_application.value_before` shows it.
5. DONE (6cb72cba). Tie-break repair for the models that read across funds (`check_draft_finding`, `int_concept_set_changed_detail`, an order in
   `int_text_proposal_verdict`), so a one-fund build equals the same fund in a full build.

## From the PR 42 review (2026-12-18), for Part 2

6. DONE (Part 2 Task 3, the commit 'Part 1 notes items 6 to 9'). Pair rule edge: a warehouse rate correction that finds no row (`target_not_found`) is not grouped with a kind correction keyed by
   context on the row it meant. The kind then stands alone, with its own old-value check.
7. DONE (Part 2 Task 3). Only a would-be conflict is relabelled (macro text_correction_conflict, second argument); every other row keeps its label. Two conflicting text, class or industry corrections on a context that is not a position end `rejected|target_not_position` in
   `int_correction_application`, where the step model says `rejected|conflict`. Both are rejected and become findings; only the label differs.
8. DONE (Part 2 Task 3: `rejected` correction_outcome, and `cmp_industry` ignores it). `int_industry_corrected` shows the correction ids of a conflicted position with no outcome, so `cmp_industry` can name a rejected
   correction as the cause. The same already holds for `expected_value_differs`. No rows today.
9. DONE (Part 2 Task 3: named ceiling 0 and listed outcome). `b2_rate_replacement_incomplete` had no named ceiling; any occurrence fails the closed outcome list instead.
