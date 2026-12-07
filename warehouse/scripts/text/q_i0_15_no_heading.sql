-- Slice I task I0 (e): published positions with no heading at the fund's industry level (Apollo 1, the others 0), per fund
-- and quarter, by case: placed_after_corrections (int_name_corrected_page_cell; int_position_heading holds positions of
-- int_page_position only), printed_no_heading_any_level (a printed row with no heading row at any level),
-- printed_other_levels_only (headings at other levels, none at the industry level). Also the production industry on them.
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published
)
, lvl as (
    select h.accession, h.context_id, h.heading_level, p.cik
    from int_position_heading h join pos p using (accession, context_id)
)
, ind as (select accession, context_id from lvl where heading_level = case when cik = '0001837532' then 1 else 0 end)
, anyh as (select distinct accession, context_id from lvl)
, corr as (select accession, context_id from int_name_corrected_page_cell)
, prod as (select accession_number as accession, src_context_id as context_id, extracted_industry as ind from stg_holdings)
select p.cik, p.report_date,
    case when c.accession is not null then 'placed_after_corrections'
         when a.accession is null then 'printed_no_heading_any_level'
         else 'printed_other_levels_only' end as case_,
    count(*) as positions, count(pr.context_id) as with_prod_row, count(pr.ind) filter (where pr.ind <> '') as prod_has_industry
from pos p
anti join ind i using (accession, context_id)
left join anyh a using (accession, context_id)
left join corr c using (accession, context_id)
left join prod pr using (accession, context_id)
group by 1, 2, 3 order by 1, 2, 3
