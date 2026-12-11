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
        ('int_industry_finding:2103e0bd151aab7f', 'open', null)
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
