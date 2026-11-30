-- CI fixture only (warehouse/ci/README.md; enabled by --vars ci_fixture: true). Totals slice T6: the blocks of the
-- fixture's first fund (int_block_check), one per total context, with status and difference in printing units, and the
-- findings (int_block_finding) by kind and key. Returns every expectation that does not hold and every row with no
-- expectation. c-46 "Total Healthcare" (added in T6) ties: 30 + 20 + 10. c-5 "Total investments" misses by -1,010 (the
-- fixture's positions were never written to add up to it): one block finding, no hint. c-6, c-23 (label rows read as
-- headings with facts, rules 4 to 6, no kind) and c-43 (an unlabelled class subtotal, no layout rule in the fixture) have
-- no membership: two layout findings (c-6 and c-23 share one layout). c-11 is the cash line. T7: c-47 "Total Technology"
-- (80 + 70 + 60 + 50 + 40 = 300) ties; the seeded trial moves a row from it to c-46 (int_block_seeded_trial).
{{ config(enabled=var('ci_fixture', false)) }}
with expected as (
    select * from (values
          ('c-5', 'not_tied', -1010.0, ['none'])
        , ('c-6', 'no_membership', null, null)
        , ('c-11', 'line_item', null, null)
        , ('c-23', 'no_membership', null, null)
        , ('c-43', 'no_membership', null, null)
        , ('c-46', 'ties', 0.0, null)
        , ('c-47', 'ties', 0.0, null)
    ) v(context_id, status, difference_units, hints)
)

, actual as (
    select context_id, status, difference_units, hints
    from {{ ref('int_block_check') }}
    where cik = '0000000001'
)

, expected_finding as (
    select * from (values
          ('block_not_tied', '0000000001|2026-03-31|total|label:total investments')
        , ('layout_not_described', 'subtotal|class|tag|none')
        , ('layout_not_described', 'subtotal|-|sum|other')
    ) v(finding_kind, finding_key)
)

, actual_finding as (
    select finding_kind, coalesce(layout_key, block_key) as finding_key
    from {{ ref('int_block_finding') }}
    where cik = '0000000001'
)

select coalesce(e.context_id, a.context_id) as context_id, 'block differs or missing' as problem
from expected e
full join actual a on a.context_id = e.context_id
where e.context_id is null or a.context_id is null
   or a.status is distinct from e.status or a.difference_units is distinct from e.difference_units
   or a.hints is distinct from e.hints
union all
select coalesce(e.finding_key, a.finding_key), 'finding differs or missing'
from expected_finding e
full join actual_finding a on a.finding_kind = e.finding_kind and a.finding_key = e.finding_key
where e.finding_key is null or a.finding_key is null
