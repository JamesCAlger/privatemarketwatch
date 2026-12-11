-- Slice I task I0, population: published positions per fund (int_row_corrected is_published), quarters, and how each is
-- placed: printed row before corrections (int_page_position one_row), placed after corrections
-- (int_name_corrected_page_cell), neither; positions with a production row (stg_holdings by accession and context).
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published
)
, page as (select accession, context_id from int_page_position where placement_status = 'one_row')
, corr as (select accession, context_id from int_name_corrected_page_cell)
, prod as (select distinct accession_number as accession, src_context_id as context_id from stg_holdings)
select p.cik, count(*) as published, count(distinct p.report_date) as quarters,
    min(p.report_date) as first_quarter, max(p.report_date) as last_quarter,
    count(*) filter (where pg.accession is not null) as printed_row,
    count(*) filter (where pg.accession is null and c.accession is not null) as placed_after_corrections,
    count(*) filter (where pg.accession is null and c.accession is null) as no_row,
    count(*) filter (where pr.accession is not null) as with_production_row
from pos p
left join page pg using (accession, context_id)
left join corr c using (accession, context_id)
left join prod pr using (accession, context_id)
group by 1 order by 1
