-- T6 fix round 1: for every not_tied block, the printed rows inside its span (between its first member row in the
-- schedule and the total row) that are not members, whose value equals the difference within one printing unit: what the
-- row is (a position, published or not, or a printed total row with its status). Read-only. Run from warehouse/.
with nt as (
    select c.*, (select min(m.member_row_index) from int_block_member m
                 where m.accession = c.accession and m.row_index = c.row_index and m.member_schedule_seq = c.schedule_seq) as top_row
    from int_block_check c where status = 'not_tied'
)
, pv as (
    select accession, context_id, value from int_field_corrected
    where field = 'fair_value' and status in ('normalised', 'corrected')
)
, rows_ as (
    select p.accession, s.schedule_seq, p.row_index, p.context_id, 'position pub=' || p.is_published::varchar as what, pv.value
    from int_page_position p
    join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
    left join pv on pv.accession = p.accession and pv.context_id = p.context_id
    where p.placement_status = 'one_row'
    union all
    select accession, schedule_seq, row_index, context_id, 'total ' || status || ' ' || coalesce(label_kind, ''), printed_fair_value
    from int_page_total_row
)
select n.cik, n.report_date, n.row_index, round(n.difference_units, 1) as units, r.row_index as inside_row, r.context_id, r.what
    , r.value
from nt n
join rows_ r on r.accession = n.accession and r.schedule_seq = n.schedule_seq
    and r.row_index > n.top_row and r.row_index < n.row_index
where not list_contains(n.member_context_ids, r.context_id)
  and abs(abs(r.value) - abs(n.difference)) < n.printing_unit
order by 1, 2, 3, 5
