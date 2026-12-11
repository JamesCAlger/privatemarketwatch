-- Slice I task I0 (a): per fund, quarter and heading level, the published positions with a heading at that level, the
-- distinct texts, and how many equal production's extracted_industry once " (continued)" and trailing footnote marks are
-- removed, white space collapsed and case folded. pct_eq_prod is over positions that have a production row. Shows which
-- level carries industry in each quarter. Population: int_row_corrected is_published; headings: int_position_heading.
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published
)
, qpos as (select cik, report_date, count(*) as published from pos group by 1, 2)
, prod as (
    select accession_number as accession, src_context_id as context_id
        , lower(trim(regexp_replace(extracted_industry, '\s+', ' ', 'g'))) as ind
    from stg_holdings
)
, h as (
    select p.cik, p.report_date, h.heading_level, h.accession, h.context_id
        , lower(trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(h.text,
            '(\s*\(\d{1,3}\))+\s*$', ''), '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'), '(\s*\(\d{1,3}\))+\s*$', ''),
            '\s+', ' ', 'g'))) as t
    from int_position_heading h join pos p using (accession, context_id)
)
select h.cik, h.report_date, h.heading_level, any_value(q.published) as published, count(*) as with_heading,
    count(distinct h.t) as texts, count(pr.context_id) as with_prod_row,
    count(*) filter (where pr.ind = h.t) as eq_prod,
    round(100.0 * count(*) filter (where pr.ind = h.t) / nullif(count(pr.context_id), 0), 1) as pct_eq_prod
from h
join qpos q using (cik, report_date)
left join prod pr using (accession, context_id)
group by 1, 2, 3 order by 1, 2, 3
