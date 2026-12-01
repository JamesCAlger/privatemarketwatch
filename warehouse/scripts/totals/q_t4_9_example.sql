-- T4: one moved position (accession and context in the first CTE; edit to look at another): its old and new heading
-- path, and the printed rows from 12 rows above to its row: headings, closing total rows, positions. Read-only. Run from
-- warehouse/.
with x as (select '0000950170-23-021206' as accession, 'C_61e0014a-f65c-4c3d-8518-93c8afc29fe4' as context_id)
, p as (select pp.* from int_page_position pp semi join x on x.accession = pp.accession and x.context_id = pp.context_id)
select 'before' as k, b.heading_row_index as row_index, b.heading_level::varchar as lvl, b.text as text
from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_position_heading_before.parquet') b
semi join x on x.accession = b.accession and x.context_id = b.context_id
union all
select 'after', a.heading_row_index, a.heading_level::varchar, a.text
from int_position_heading a semi join x on x.accession = a.accession and x.context_id = a.context_id
union all
select 'row', d.row_index
    , coalesce('H' || h.level, 'T' || c.close_by || ':' || coalesce(c.close_level::varchar, '-'), case when pp.row_index is not null then 'P' end, '')
    , array_to_string(list_filter(d.cells, z -> trim(z) <> ''), ' | ')[1:110]
from stg_filed_document_row d
join p on p.accession = d.accession and d.row_index between p.row_index - 12 and p.row_index
left join int_page_heading h on h.accession = d.accession and h.row_index = d.row_index
left join int_page_heading_close c on c.accession = d.accession and c.row_index = d.row_index
left join (select distinct accession, row_index from int_page_position where placement_status = 'one_row') pp
    on pp.accession = d.accession and pp.row_index = d.row_index
order by 1 desc, 2
