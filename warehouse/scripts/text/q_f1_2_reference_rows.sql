-- Text slice F task F1 (2026-12-10): the rows of the reference set for the marker read. 40 published positions per fund with a
-- single printed row, chosen by a hash of (accession, context_id) over all filings (deterministic; rows with and without
-- markers fall in as they come). For each: the printed cells of the row exactly as the filed layer holds them
-- (stg_filed_document_row, no page model in between) and the cells of the table's header row. The reader sees item_id,
-- header_cells and row_cells only (scripts/text/f1_export_reference.py writes that sheet and, apart, the key).
with pos as (
    select p.accession, p.context_id, p.cik, p.report_date, p.row_index, p.table_index
        , row_number() over (partition by p.cik order by md5(p.accession || '|' || p.context_id)) as rn
    from int_page_position p
    where p.is_published and p.placement_status = 'one_row'
      and p.cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
)

select
    'R' || substr(md5(p.accession || '|' || p.context_id), 1, 10) as item_id
    , p.cik
    , p.accession
    , p.context_id
    , p.report_date
    , p.row_index
    , to_json(h.cells) as header_cells
    , to_json(r.cells) as row_cells
from pos p
join stg_filed_document_row r on r.accession = p.accession and r.row_index = p.row_index
left join int_page_table t on t.accession = p.accession and t.table_index = p.table_index
left join stg_filed_document_row h on h.accession = p.accession and h.row_index = t.header_row_index
where p.rn <= 40
order by item_id
