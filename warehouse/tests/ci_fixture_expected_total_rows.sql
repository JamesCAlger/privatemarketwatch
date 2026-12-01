-- CI fixture only (warehouse/ci/README.md; enabled by --vars ci_fixture: true). Totals slice T3: the printed total rows
-- of the fixture's first fund (int_page_total_row), one per context, with label kind, status and printed fair value, and
-- the findings (int_page_total_row_finding) by status and key. Returns every expectation that does not hold and every row
-- with no expectation. c-43 (T3) is the unlabelled subtotal: its first non-empty cell is its cost. Fix round 1: c-44 is a
-- legal-entity total printed in the fund's schedule (a finding, the false positive of the JV-schedule rule); c-45 the
-- same kind of total printed in the JV's own schedule (table schedule_jv, unpublished positions only: a count).
{{ config(enabled=var('ci_fixture', false)) }}
with expected as (
    select * from (values
          ('c-5', 'total', 'aggregate', 4000.0)
        , ('c-6', 'other', 'aggregate', 300.0)
        , ('c-11', 'cash', 'aggregate', 80.0)
        , ('c-19', 'other', 'context_unresolved', 45.0)
        , ('c-22', 'other', 'context_unresolved', 101.0)
        , ('c-23', 'other', 'aggregate', 400.0)
        , ('c-26', 'total', 'context_unresolved', 20.0)
        , ('c-43', 'none', 'aggregate', 60.0)
        , ('c-44', 'total', 'context_not_aggregate', 460.0)
        , ('c-45', 'total', 'entity_schedule_total', 460.0)
        -- totals slice T6: "Total Healthcare", a labelled industry subtotal (a block that ties)
        , ('c-46', 'total', 'aggregate', 60.0)
        -- totals slice T7: "Total Technology", a second labelled industry subtotal (a block that ties)
        , ('c-47', 'total', 'aggregate', 300.0)
    ) v(context_id, label_kind, status, printed_fair_value)
)

, actual as (
    select context_id, label_kind, status, cast(printed_fair_value as double) as printed_fair_value
    from {{ ref('int_page_total_row') }}
    where cik = '0000000001'
)

-- fix round 1 (review minor 4): the findings by status and key, not a bare count
, expected_finding as (
    select * from (values
          ('context_unresolved', 'label:mu fund lp')
        , ('context_unresolved', 'label:omicron llc')
        , ('context_unresolved', 'label:total rho corp')
        , ('context_not_aggregate', 'label:total investments in fixture jv llc')
    ) v(status, finding_key)
)

, actual_finding as (
    select status, finding_key
    from {{ ref('int_page_total_row_finding') }}
    where cik = '0000000001'
)

select coalesce(e.context_id, a.context_id) as context_id, 'total row differs or missing' as problem
from expected e
full join actual a on a.context_id = e.context_id
where e.context_id is null or a.context_id is null
   or a.label_kind is distinct from e.label_kind or a.status is distinct from e.status
   or a.printed_fair_value is distinct from e.printed_fair_value
union all
select coalesce(e.finding_key, a.finding_key), 'finding differs or missing'
from expected_finding e
full join actual_finding a on a.status = e.status and a.finding_key = e.finding_key
where e.finding_key is null or a.finding_key is null
