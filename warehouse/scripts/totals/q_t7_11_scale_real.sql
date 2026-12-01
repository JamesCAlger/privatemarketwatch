-- T7 fix round 1 (controller ruling 20): the REAL misses (int_block_check, status not_tied) that carry the new hint
-- scale_slip_1000, and how many members would match without the guard (a member equals_one_member also names).
-- Part 'all': not_tied blocks and blocks with the hint. Read-only. Run from warehouse/.
with nt as (select * from int_block_check where status = 'not_tied')
, pv as (
    select accession, context_id, cast(value as decimal(38, 10)) as fv
    from int_field_corrected where field = 'fair_value' and status in ('normalised', 'corrected')
)
, unguarded as (
    select n.accession, n.row_index, count(*) as members_unguarded
    from nt n
    join int_block_member m on m.accession = n.accession and m.row_index = n.row_index and m.member_kind = 'position'
    join pv on pv.accession = m.accession and pv.context_id = m.member_context_id
    where pv.fv <> 0 and (abs(n.difference - 0.999 * pv.fv) < n.printing_unit or abs(n.difference + 999 * pv.fv) < n.printing_unit)
    group by 1, 2
)
select 'block' as part, n.cik, n.report_date, n.accession, n.row_index, n.level, n.difference_units
    , array_to_string(n.hints, '|') as hints, array_to_string(n.hint_rows, '; ') as hint_rows, u.members_unguarded
from nt n left join unguarded u using (accession, row_index)
where list_contains(n.hints, 'scale_slip_1000') or u.members_unguarded is not null
union all
select 'all', null, null, null, count(*), null, null
    , cast(count(*) filter (where list_contains(hints, 'scale_slip_1000')) as varchar), null, null
from nt
order by part, cik, report_date, row_index
