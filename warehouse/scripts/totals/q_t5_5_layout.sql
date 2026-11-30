-- T5 exploration: the heading rows and printed total rows of ONE FITTED filing in document order, with the number of
-- position rows (any position, published or not) between each listed row and the one before it, and the first column
-- text of the first such position. Edit the accession (must be a fitted filing of holdout_2026-11-30.csv); the query
-- returns nothing for a filing that is not fitted. Read-only. Run from warehouse/.
with acc as (
    select accession from read_csv('scripts/totals/holdout_2026-11-30.csv', all_varchar = true)
    where role = 'fitted' and accession = '0001812554-26-000060'
)
, posrow as (
    select p.accession, p.row_index, s.schedule_seq from int_page_position p
    join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
    semi join acc a on a.accession = p.accession where p.placement_status = 'one_row'
)
, listed as (
    select 'H' as k, h.schedule_seq, h.row_index, 'L' || h.level || case when h.is_continuation then ' cont' else '' end as info
        , h.text as text
    from int_page_heading h semi join acc a on a.accession = h.accession
    union all
    select 'T', t.schedule_seq, t.row_index, coalesce(c.close_by, t.status) || ' ' || coalesce(array_to_string(t.kinds, ','), '')
        , coalesce(t.printed_label, '') || ' = ' || cast(t.printed_fair_value as varchar) || ' [' || coalesce(array_to_string(t.members, ';'), '') || ']'
    from int_page_total_row t semi join acc a on a.accession = t.accession
    left join int_page_heading_close c on c.accession = t.accession and c.row_index = t.row_index
)
, ordered as (
    select *, lag(row_index) over (partition by schedule_seq order by row_index) as prev_row from listed
)
select o.k, o.schedule_seq as sch, o.row_index as row, o.info
    , (select count(*) from posrow p where p.schedule_seq = o.schedule_seq and p.row_index < o.row_index and p.row_index > coalesce(o.prev_row, -1)) as pos_before
    , o.text[1:150] as text
from ordered o order by o.schedule_seq, o.row_index
