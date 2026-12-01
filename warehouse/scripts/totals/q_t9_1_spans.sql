-- T9: span sizes (printed rows from the block's first same-schedule member to its total row) of the not_tied blocks
with nt as (select * from int_block_check where status = 'not_tied')
, sp as (
    select n.block_id, n.level, n.row_index, n.member_count, n.printing_unit, n.difference_units, n.hints,
        min(m.member_row_index) filter (where m.member_schedule_seq = n.schedule_seq) as first_row,
        count(*) filter (where m.member_schedule_seq <> n.schedule_seq) as other_sched,
        count(*) filter (where m.member_row_index is null) as no_row
    from nt n join int_block_member m on m.accession = n.accession and m.row_index = n.row_index
    group by all)
, cells as (select accession, row_index, count(*) c, sum(length(text)) ch from int_page_cell group by all)
select (select count(*) from nt) as findings, level, count(*) n,
  min(row_index - first_row) as min_span, median(row_index - first_row) as med_span, max(row_index - first_row) as max_span,
  sum(other_sched) other_sched_members, sum(no_row) no_row_members, max(member_count) max_members
from sp group by level order by 2
