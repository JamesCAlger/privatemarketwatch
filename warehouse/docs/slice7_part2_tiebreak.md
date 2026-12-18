# Slice 7 Part 2, Task 1: tie-break repair

Two choices depended on row order, so a one-fund build named another example than the full build (group C of `slice7_one_fund_build.md`).

- Macro `check_draft_finding`: `example` is `max_by` over `report_date|accession|context_id`. Detail rows that tie on that key (null accession
  and context in `int_concept_set_changed_detail`, several corrections on one row in `correction_not_applied`) gave an arbitrary example. The key
  now ends with `|example`, so the largest text wins a tie.
- `int_text_proposal_verdict`: `string_agg(distinct ...)` of `confirming`, `contradicting`, `contradicting_small` and `label_changed_by` had no
  order. All four now carry `order by` on their own value. No other unordered `string_agg` or `list` is in the model.
- Unit test `check_draft_finding_example_tie` (in `_check_findings.yml`): the largest text wins a tie; a later report date still wins over a
  larger text. It passes.

## Before: Apollo alone against the reference (`target/slice7p2_before.duckdb`, the full build on the branch code)

323 tables compared, 31 differ: groups A and B, plus group C (`int_concept_set_changed_finding` 2 rows, `int_correction_not_applied_finding` 2,
`int_text_proposal_verdict` 2, `ledger_finding` 2, `ledger_state` 2, `ledger_queue` 2). CSV: `target/scratch/p2_apollo_before_compare.csv`.

## After: Apollo alone against the repaired full build

323 tables compared, 25 differ: groups A and B only (dim_adviser, dim_date, dim_entity, fact_fund_period, int_text_base_rate_window,
int_text_check_shape_legs, int_text_name_proposal_break/case/fit/page, ledger_finding_attribute, left-only counts equal to the before run).
No group C model differs. CSV: `target/scratch/p2_apollo_after_compare.csv`.

## What the repair changed in the full build (reference against repaired)

Ignoring `example`, `summary` and the `checks_*` lists: 323 tables, 0 differ. Without the ignore, six tables differ, only in those columns:
`int_concept_set_changed_finding` 9 rows, `int_correction_not_applied_finding` 5, `ledger_finding` 5 (`summary`), `ledger_state` 5, `ledger_queue` 5,
`int_text_proposal_verdict` 1 (`checks_contradicting_small`: `number_tag,leg_arithmetic,leg_arithmetic` became the sorted
`leg_arithmetic,number_tag,leg_arithmetic`). The column names in the plan's `--ignore` list (`confirming` ...) are `checks_confirming`
... in the table; the first comparison with the plan's names showed that one row.

## Stop check

`finding_id` and `seen` (ledger_finding, ledger_state, ledger_queue): 0 values differ either way; row count 439 in all three tables, both
databases. `ledger_*` has no `decision` column (`deciding_*` columns are in ledger_state, unchanged by the ignore comparison). Of 255 tests
common to the reference run and the repaired run, 0 changed status. No pin moved.
