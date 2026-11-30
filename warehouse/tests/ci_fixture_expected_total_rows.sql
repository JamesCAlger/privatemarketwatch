-- CI fixture only (warehouse/ci/README.md; enabled by --vars ci_fixture: true). Totals slice T3: the printed total rows
-- of the fixture's first fund (int_page_total_row), one per context, with label kind, status and printed fair value, and
-- the findings (int_page_total_row_finding). Returns every expectation that does not hold and every row with no
-- expectation. c-43 (added in T3) is the unlabelled subtotal: its first non-empty cell is its cost.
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
    ) v(context_id, label_kind, status, printed_fair_value)
)

, actual as (
    select context_id, label_kind, status, cast(printed_fair_value as double) as printed_fair_value
    from {{ ref('int_page_total_row') }}
    where cik = '0000000001'
)

select coalesce(e.context_id, a.context_id) as context_id, 'total row differs or missing' as problem
from expected e
full join actual a on a.context_id = e.context_id
where e.context_id is null or a.context_id is null
   or a.label_kind is distinct from e.label_kind or a.status is distinct from e.status
   or a.printed_fair_value is distinct from e.printed_fair_value
union all
select '-', 'findings are not the three unresolved rows'
where (select count(*) from {{ ref('int_page_total_row_finding') }} where cik = '0000000001') <> 3
