-- T7: the printed rows near |delta| for the two small 'change' cases of q_t7_4 (within one printing unit of 1,000 and
-- 2,000 dollars), their row, schedule, and the blocks whose membership holds them. Read-only. Run from warehouse/.
with plan as (
    select * from (values
          ('chg-minus2', '0001193125-26-449955', 2000.0)
        , ('chg-plus1', '0001628280-26-056772', 1000.0)
    ) v(case_id, accession, d)
)
, pv as (
    select accession, context_id, cast(value as decimal(38, 10)) as fv
    from int_field_corrected where field = 'fair_value' and status in ('normalised', 'corrected')
)
, pr as (
    select p.accession, s.schedule_seq, p.row_index, p.context_id, 'position' as k, pv.fv as v
    from int_page_position p join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
    left join pv on pv.accession = p.accession and pv.context_id = p.context_id
    where p.placement_status = 'one_row'
    union all
    select accession, schedule_seq, row_index, context_id, 'total', printed_fair_value from int_page_total_row
)
select pl.case_id, pr.*
    , (select list(m.row_index order by m.row_index) from int_block_member m
        where m.accession = pr.accession and m.member_context_id = pr.context_id) as in_blocks
from plan pl join pr on pr.accession = pl.accession and abs(abs(pr.v) - pl.d) < 1000
order by 1, row_index
