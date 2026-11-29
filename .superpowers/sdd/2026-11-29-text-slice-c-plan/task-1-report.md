# Task C1 report

Status: DONE

## Step 1 findings
- N1, N2, N3 each had one plain test (no `baseline_` prefix since slice L task L10), so the CI fixture already ran them, as warnings.
- Severity was set in each test's `config(severity='warn', warn_if='>' ~ var('name_hard_max')[...])`; ceilings are `name_hard_max` in `dbt_project.yml` (0 each). The fixture does not override that var.

## What changed
- The three test files: `severity='error', error_if='>' ~ var(...)` (ceiling 0), header note added. `dbt_project.yml` comment updated.
- `warehouse/scripts/text/q_c1_counts.sql` (new), C1 section in `baseline_text_class_2026-11-29.md`, one line in HANDOFF under item 5, changelog entry.
- No fixture change needed: all three give 0 in the fixture build. No case test added: coverage already existed.

## Which case proves each constraint bites
- N1: `int_label_part_rebuild_cases` (g2, g4, g5, g6, g8, g9) and unit test `int_text_name_constraint_n6_n7_n10` (n1b fail).
- N2: unit test `int_name_corrected_constraint_cases` (q2, q3 fail).
- N3: unit test `int_text_name_constraint_n6_n7_n10` (q3 instrument not in row, q5 carried row not above) and `int_text_name_constraint_cases` (b2, b4).
  Note: N3's other issuer-side problems (other schedule, heading row, total row, row not found) have no invented case; only "carried row not above" and "instrument not in row" do. Not added (it needs a larger unit test).

## Measured counts (q_c1_counts.sql)
N1 0 fail of 177,182; N2 0 of 63,785; N3 0 fail, 63,724 pass, 1 not applicable.

## Test lines
- Full build: `PASS=1431 WARN=138 ERROR=0 TOTAL=1569` (unchanged: a passing warn test counted as PASS).
- pytest: 390 passed.
- CI fixture: `PASS=995 WARN=5 ERROR=0 TOTAL=1000`, unit PASS=107, second build PASS=66, name finding ids identical.

## Rulings I made, with the cost if wrong
- Left the extra N3 issuer-side cases out of scope (brief asks for one covering case per constraint). Cost: a future regression of those four branches would be caught only by real data.

## Not done
No push, no model changes, no fixture changes. Logs in `scratch/2026-11-29_c1/`.
