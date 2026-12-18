-- Totals slice T8: the CI fixture's ledger. The fixture's own decisions store (ci/fixture/ledger/, written by
-- make_fixture_store.py; vars ledger_decisions_dir and ledger_hashes_file) holds one decision of each kind; this test
-- states the state every fixture finding id must get, and fails on any difference in either direction (a missing row,
-- an extra row, another state or resolved reason). It also checks the id_changed orphan names its candidate. Runs only
-- in the fixture build (var ci_fixture).
{{ config(enabled=var('ci_fixture', false)) }}
with expected as (
    select * from (values
        ('int_page_total_row_finding:8275739da37944c6', 'proposed', null),
        ('int_block_finding:bfbca6f1a2111050', 'disposed', null),
        ('int_text_name_finding:e2467212c2ac6876', 'reopened', null),
        ('int_text_class_finding:aa34e61e66b4b82c', 'check_repair_requested', null),
        ('int_page_total_row_finding:94aa512dc872b6ef', 'fix_recorded', null),
        ('int_block_finding:0000000000000000', 'resolved', 'fixed'),
        ('int_page_total_row_finding:00000000000000aa', 'not_produced', 'id_changed'),
        ('int_block_finding:2c30b3b5ad0e0dad', 'open', null),
        ('int_block_finding:ae98c8e0ceb1930f', 'open', null),
        ('int_page_total_row_finding:688015ba48101bf9', 'open', null),
        ('int_page_total_row_finding:76faec11d815283c', 'open', null),
        ('int_text_class_constraint_finding:266688971587ebe8', 'open', null),
        ('int_text_class_constraint_finding:d1c4f2e558b710e0', 'open', null),
        ('int_text_class_finding:03d3dcb163998a88', 'open', null),
        ('int_text_name_finding:13ce81c19e2551b3', 'open', null),
        -- Row coverage (2026-12-01): fund 1's rows 40 to 42 are printed after its Total investments row (in no block);
        -- fund 2 prints no total row, so none of its positions is in a block. Text slice I task I9: fund 3 now prints "Total
        -- Software" (c-48), which ties over all three of its positions, so its finding (a04a094a73634351) is no longer produced
        ('int_row_coverage_finding:651047cc29c72ab2', 'open', null),
        ('int_row_coverage_finding:8e65acfeac802f3a', 'open', null),
        -- Text slice I task I9: fund 3's tied "Total Software" block names another industry than its positions read (Zephyr)
        ('int_industry_finding:2103e0bd151aab7f', 'open', null),
        -- Slice 6 S5 and S10a (2026-12-14): the three finding models by reason, rule key and absent-rate group. Fund 1's c-31 is the
        -- fixture's one unsigned rule candidate (R1d on its principal); the absent all-in rates of funds 1 and 3 sit in tables with no
        -- ruled rate column (the fixture has no rate_column rule); every other fixture unresolved value either fits a reason (c-17 a
        -- rate header with no rule; the no_heading_at_level industries of fund 1) or is unexplained. The reason list was written
        -- against the five funds' rows, so the fixture's gics, footnote and no-rule industry values sit in unexplained.
        ('int_owner_rule_pending_finding:664355e4754a2f31', 'open', null),
        ('int_absent_rate_finding:1b55459cf1f87861', 'open', null),
        ('int_absent_rate_finding:502334d7e066d717', 'open', null),
        ('int_unresolved_value_finding:08ff4d343f440150', 'open', null),
        ('int_unresolved_value_finding:0cb4a1d0469503ed', 'open', null),
        ('int_unresolved_value_finding:22700f272fed573a', 'open', null),
        ('int_unresolved_value_finding:2e54371fa38acdad', 'open', null),
        ('int_unresolved_value_finding:2f59f30ad096e544', 'open', null),
        ('int_unresolved_value_finding:49d242133201a845', 'open', null),
        ('int_unresolved_value_finding:4e777d4eec2ddaa6', 'open', null),
        ('int_unresolved_value_finding:5674ce65fd4f662b', 'open', null),
        ('int_unresolved_value_finding:6f7287bc1510a5a4', 'open', null),
        ('int_unresolved_value_finding:98800e07bd1b774d', 'open', null),
        ('int_unresolved_value_finding:995c33cf61afc879', 'open', null),
        ('int_unresolved_value_finding:9d0ad8765c9e16b5', 'open', null),
        ('int_unresolved_value_finding:a11d12f43256f133', 'open', null),
        ('int_unresolved_value_finding:a48abfdadf635e53', 'open', null),
        ('int_unresolved_value_finding:b7143a7b395a9616', 'open', null),
        ('int_unresolved_value_finding:dbf98a9c4946ac0a', 'open', null),
        ('int_unresolved_value_finding:e2890451a94661e9', 'open', null),
        ('int_unresolved_value_finding:e5c4470424f73481', 'open', null),
        ('int_unresolved_value_finding:ea2870d67b09e538', 'open', null),
        ('int_unresolved_value_finding:f457bcae9d64843e', 'open', null),
        ('int_unresolved_value_finding:fb905e925741e846', 'open', null),
        ('int_unresolved_value_finding:ffb30cf5c141d509', 'open', null),
        -- Slice 6 (2026-12-15, owner checkpoint 2): the S6 checks and the S5/S10 findings over existing data entered the ledger. The
        -- fixture trips four of them: corrections not applied (fund 1's relabel on c-19, the by-context row whose target is
        -- not found (slice 7 Task 3: the agent leaf keyed by a production row id left the fixture), the deferred bdc_dimensions_raw rule; fund 2's row correction with no target), fund 1's equity share count, fund
        -- 1's c-40 tagged non-accrual with no marker, and fund 1's unresolved rows c-19, c-22 and c-26
        -- c-41 (the unfunded marker, no commitments table in its filing): marked_not_in_table, one position
        ('int_commitment_table_finding:3ae70d630252fc17', 'open', null),
        -- slice 7 task 4: 02309a8ec05f0498 is fund 1's new (warehouse) principal correction on c-24, rejected expected_value_differs
        ('int_correction_not_applied_finding:02309a8ec05f0498', 'open', null),
        ('int_correction_not_applied_finding:4388f513423803b3', 'open', null),
        ('int_correction_not_applied_finding:b1b79d8c37669c50', 'open', null),
        ('int_correction_not_applied_finding:f5372b2a2ae35715', 'open', null),
        ('int_correction_not_applied_finding:fd690497980c4eee', 'open', null),
        ('int_equity_shares_finding:fc86357ec5431cdf', 'open', null),
        ('int_status_tag_only_finding:a6aa3dc977af8da2', 'open', null),
        ('int_unresolved_row_finding:0def0878c8077e57', 'open', null),
        ('int_unresolved_row_finding:dbb8ab032c3e7a7c', 'open', null),
        ('int_unresolved_row_finding:eec20661a6789428', 'open', null),
        -- Slice 6 S7 (2026-12-15): the former warning test baseline_int_label_unparsed is a finding source; fund 3's label c-3 is
        -- unparsed on purpose (head_brand_not_found, ci/README.md), so it is one finding
        ('int_label_unparsed_finding:cc9a2ab13aa60955', 'open', null),
        -- Slice 6 check findings (2026-12-15, ci/README.md): fixture rows for seven sources that had none. Fund 1: c-17's PIK
        -- rate 42.5 (rate_bound), c-38's principal -11 (negative_value, its principal and dollar principal groups), c-40's
        -- principal 950 against a fair value of 90 (value_ratio), c-4's maturity 2025-06-30, accruing (past_maturity_accruing).
        -- Fund 2: c-2's cost filed in euros with no rule (foreign_unit; the cost and its currency are also two unexplained
        -- unresolved values), its printed reference-rate code 'Kappa' that no rule maps (reference_rate_unread). The fixture's
        -- side-observations store (ci/fixture/ledger/make_side_observation_store.py) holds one observation to confirm
        ('int_rate_bound_finding:60b31b81d2d3cbc6', 'open', null),
        ('int_negative_value_finding:92a29be2c2bd2621', 'open', null),
        ('int_negative_value_finding:f1e3430828630030', 'open', null),
        ('int_value_ratio_finding:cd6d390fc654d529', 'open', null),
        ('int_past_maturity_accruing_finding:9c43710b7edbe4ed', 'open', null),
        ('int_foreign_unit_finding:543ea4268a2782e6', 'open', null),
        ('int_unresolved_value_finding:d130d74a33592283', 'open', null),
        ('int_unresolved_value_finding:ee4b41b2f7d4a409', 'open', null),
        ('int_reference_rate_unread_finding:fbdde733e12aa3c0', 'open', null),
        ('int_side_observation_finding:377bd32641896558', 'open', null)
    ) as t(finding_id, state, resolved_reason)
)

, actual as (
    select finding_id, state, resolved_reason from {{ ref('ledger_state') }}
)

select coalesce(e.finding_id, a.finding_id) as finding_id, e.state as expected_state, a.state as actual_state
    , e.resolved_reason as expected_reason, a.resolved_reason as actual_reason
from expected e
full outer join actual a on a.finding_id = e.finding_id
where e.state is distinct from a.state or e.resolved_reason is distinct from a.resolved_reason
union all
select o.finding_id, 'candidate int_page_total_row_finding:76faec11d815283c', array_to_string(o.candidate_finding_ids, ','), null, null
from {{ ref('ledger_orphan_decision') }} o
where o.reason_gone = 'id_changed'
  and o.candidate_finding_ids is distinct from ['int_page_total_row_finding:76faec11d815283c']
