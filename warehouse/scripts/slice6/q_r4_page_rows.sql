-- Slice 6 close (2026-12-15), owner asked for a page read of rule R4 (principal on structured equity): the printed row of twelve
-- R4 candidate positions of the latest filing that has them, the table's header lines, and the heading kept above. Read-only.
with cand as (
    select distinct c.accession, c.context_id
    from main.int_class_value_candidate c
    where c.rule = 'R4'
)
, latest as (
    select p.accession from cand c join main.int_page_position p using (accession, context_id)
    group by 1 order by max(p.report_date) desc limit 1
)
, pos as (
    select p.accession, p.context_id, p.row_index, p.table_index
    from cand c join main.int_page_position p using (accession, context_id)
    where p.accession in (select accession from latest) and p.placement_status = 'one_row'
    order by p.row_index limit 12
)
select 'header' as part, cast(c.table_index as varchar) || ':' || cast(c.row_in_table as varchar) as at
     , string_agg(c.text, ' | ' order by c.col_start) as printed
from main.int_page_cell c
join main.int_page_table t on t.accession = c.accession and t.table_index = c.table_index
where (c.accession, c.table_index) in (select accession, table_index from pos)
  and c.row_in_table <= t.header_last_row_in_table
group by all
union all
select 'heading', cast(h.heading_row_index as varchar), 'level ' || cast(h.heading_level as varchar) || ': ' || h.text
from (select distinct ph.heading_row_index, ph.heading_level, ph.text
      from main.int_position_heading ph join pos using (accession, context_id)) h
union all
select 'row ' || pos.context_id, cast(pos.row_index as varchar), string_agg(c.text, ' | ' order by c.col_start)
from pos join main.int_page_cell c on c.accession = pos.accession and c.row_index = pos.row_index
group by all
order by 1, 2
