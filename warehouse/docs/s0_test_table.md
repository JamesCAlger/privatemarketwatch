# S0 item 2: the warning tests, one by one

Source: `target/run_results.json` of the full build of 2026-12-11 17:43 UTC, `target/manifest.json`, the test SQL
under `tests/` and `tests/generic/`. Table: `docs/s0_test_table.csv`. Script: `scripts/slice6/s0_test_table.py.txt`
(re-run to regenerate; the hand-written columns live in the script).

## Counts

- Warning tests: 149. Matches the spec (147 at a ceiling above zero + 2 warn-only).
- Warn-only tests (severity warn, no error level): `baseline_int_block_layout_not_described` (1 failure),
  `baseline_int_block_no_membership` (2 failures). Their failures are rises above a per-fund ceiling, not whole counts.
- Tests at ceiling zero that pass: 289. Identified as status `pass` with config `error_if = '>0'` (a ceiling variable
  that resolves to 0). Not counted: 1,476 plain tests (`error_if != 0`, severity error) and 24 passing tests with
  severity warn; those are ordinary tests, not ceilings. The 289 matches the spec figure.
- All 149 were classified; none left unclassified.

| Group | Tests | Failures today | Treatment |
|---|---|---|---|
| comparison | 55 | 98,177 | pin |
| bookkeeping | 33 | 5,873 | pin |
| parsing | 13 | 10,609 | pin |
| held_slice9 | 5 | 527 | pin |
| reader_coverage | 32 | 53,702 | finding |
| value_doubt | 11 | 638 | finding |
| Total | 149 | 169,526 | |

Per treatment: pin 106 (55 + 33 + 13 + 5), finding 43 (32 + 11).

Against the spec: spec had 53 comparison, 42 bookkeeping/parsing, 49 findings, 5 held. Here: 55, 46, 43, 5.
Findings are 6 fewer than the spec's 49; comparison 2 more; bookkeeping/parsing 4 more.

## Tests where the group differs from what the spec implies

1. `baseline_filed_fair_value_no_fact` (2,009): spec example of a finding. Classified `comparison`: it reads
   `stg_holdings` (production's rows) against the filing. UNCERTAIN; if the owner wants it as a finding, the warehouse
   equivalent is a published position with no read fair value.
2. `baseline_filed_fair_value_differs_corrected` (2): same reason, `comparison`, uncertain.
3. `baseline_int_text_legend_rule_disagrees` (4), `baseline_int_text_proposal_contradicted` (4),
   `baseline_int_text_proposal_contradicted_small` (5): classified `bookkeeping`. They count rules and agent proposals,
   not published values. UNCERTAIN (could be value_doubt).
4. `baseline_int_label_row_number_page_held` (7), `baseline_int_page_name_cell_cut_refused` (37),
   `baseline_int_page_field_fact_no_column` (36), the four `baseline_int_page_total_row_*` tests (8, 2, 1,641, 8):
   classified `parsing`; each could be read as reader_coverage. UNCERTAIN. The ledger already carries 10 total-row
   findings that may cover the total-row ones.
5. `baseline_int_filing_refused` (2): classified `reader_coverage`, though the spec groups "filing set" tests under
   comparison. It reads only `int_filing_selected`, with no production side. UNCERTAIN.
6. `baseline_int_field_read_cost_filer_concept` (196): `value_doubt`, but its header calls it measured and
   informational. UNCERTAIN (could be bookkeeping / pin).
7. `baseline_int_correction_target_production_bridge` (67): `bookkeeping`; resolves a target through production's
   bridge, could be comparison.
8. All spec examples other than 1 are classified as the spec implies (finding): `filed_position_fact_no_row`,
   `text_rate_constraint_fail`, `label_unparsed`, `reference_rate_code_not_mapped`, `reference_rate_column_not_found`,
   `aggregate_fair_value_two_precisions`, `repeated_commitment_value`, `field_normalised_sum_not_tied`,
   `maturity_before_report_date`. The five `one_*` tests are `held_slice9`.

## Things the owner should see

- The `cmp_amount` / `cmp_rate` / `cmp_cause` pins include open items: causes `owner_review` and `not_yet_explained`
  (e.g. `baseline_cmp_published_not_yet_explained` 2, `baseline_cmp_amount_published_principal_amount_owner_review` 166,
  `baseline_cmp_amount_published_shares_owner_review` 48). Pinning freezes an unresolved cause. The note column says so.
- The 15 `baseline_int_field_normalised_unresolved_*` tests are the spec 2.4 "unresolved field values" source. The
  `interest_rate` and `interest_rate_cash` tests have equal counts (1,886 / 15 / 6 / 1); probably the same rows counted twice
  (not verified).
- `baseline_int_field_read_unresolved_*` (4 tests) are at the read stage, before the normalised stage that spec 2.4
  names; overlap with the 6,212 needs checking.
- `baseline_int_text_reference_rate_code_not_mapped` has 43,437 failures; as a finding it would be the largest group
  by far (its header calls these agent work, not errors).
- Rows: three tests have only an aggregate count, not a row list (`rows=no`): the two block tests (one row per fund)
  and `baseline_int_text_rate_unread` (one row per group of cells). Every other test selects identifiable rows (a few
  select a fund-date, a table or a rule rather than a position: noted per row).

## Not verified

- `what_it_counts` comes from reading each SQL file's select and header; for the generic tests (cmp, corrections,
  unresolved) from the macro under `tests/generic/`. I did not run the SQL or open the database.
- Group assignments marked UNCERTAIN in the note column are judgement calls.
- `covered_by` is matched by meaning to the spec 2.4 list, not by reading a design for those models (none exists yet).
- The `_set` and `_fund_ceiling` sibling tests (e.g. `int_field_normalised_sum_not_tied_set`,
  `int_label_unparsed_fund_ceiling`) were not examined; they are not in the warning list.
- `ceiling_value` is the number in the compiled `error_if`; for generic tests `ceiling_var` is the var path assembled from
  the macro, not read back from the compiled SQL.

Note, 2026-12-14: the script is kept as `scripts/slice6/s0_test_table.py.txt`. Its hand-written descriptions name models, and the model map (`scripts/model_map.py`) counts any `.py` file under `scripts/` that names a model as a reader of it. The script reads no model, only `run_results.json` and `manifest.json`. To run it, copy it to a `.py` name outside `warehouse/scripts`.
