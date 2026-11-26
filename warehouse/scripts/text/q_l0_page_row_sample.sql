-- Text slice L measurement 2, 2026-11-26: the printed row of sample published positions, cell by cell with the column
-- header, and the label beside it. Two positions per fund at the first and last quarter, plus the row above. Read-only.
with p as (
    select pp.cik, pp.report_date, pp.accession, pp.context_id, pp.table_index, pp.row_index, cf.identifier_label as label
        , row_number() over (partition by pp.cik, pp.report_date order by hash(pp.context_id)) as rn
        , min(pp.report_date) over (partition by pp.cik) as q0, max(pp.report_date) over (partition by pp.cik) as q1
    from int_page_position pp join int_context_feature cf using (accession, context_id)
    where pp.is_published
)
, s as (select * from p where rn <= 2 and report_date in (q0, q1))
, rows_ as (
    select s.cik, s.report_date, s.label, s.accession, s.row_index as pos_row, r.off, s.row_index + r.off as row_index, s.table_index
    from s cross join (values (-1), (0)) r(off)
)
select r.cik, r.report_date, r.off, left(r.label, 70) as label
    , string_agg(coalesce(col.header_text, '?') || '=' || left(cc.text, 40), ' ; ' order by cc.col_start) as cells
from rows_ r
join int_page_cell_column cc on cc.accession = r.accession and cc.row_index = r.row_index
left join int_page_column col on col.accession = cc.accession and col.table_index = cc.table_index and col.column_index = cc.column_index
group by 1, 2, 3, 4, r.pos_row order by 1, 2, r.pos_row, 3
