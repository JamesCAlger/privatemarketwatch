-- Slice 6 S1: cmp_rate maturity rows where production holds a date and this layer would still hold none after the page
-- read (q_s1_cmp_predict.sql new_empty -> new_empty): the page cell, the placement, the production date and source.
with pos as (
    select accession, context_id, placement_status, row_index, table_index
    from main.int_page_position
), page as (
    select p.accession, p.context_id, p.placement_status, t.text
    from pos p
    left join main.int_text_cell t on t.accession = p.accession and t.row_index = p.row_index and t.table_index = p.table_index
                                  and t.header_signature = 'maturitydate'
)
select r.basis, r.cik, r.report_date, r.accession, r.context_id, r.date_production, r.production_source
     , coalesce(pg.placement_status, '(not in int_page_position)') as placement, pg.text as page_text
from main.cmp_rate r
left join page pg on pg.accession = r.accession and pg.context_id = r.context_id
where r.field = 'maturity_date' and r.date_new is null and r.date_production is not null
  and not (coalesce(regexp_full_match(trim(pg.text), '\d{1,2}(/\d{1,2})?/\d{4}'), false))
order by 1, 2, 3
