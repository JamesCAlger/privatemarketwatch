-- Slice I task I0 (a): q_i0_3 on the cleaned text (" (continued)" and trailing footnote marks removed, white space collapsed,
-- case folded, as q_i0_11): per fund, the (industry-level heading, production extracted_industry) pairs that differ, on
-- published positions that have a production row, with positions and quarters; the ten largest per fund. Positions with no
-- production row are left out (they are counted in q_i0_9).
with pos as (select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published)
, prod as (
    select accession_number as accession, src_context_id as context_id, coalesce(trim(extracted_industry), '(none)') as ind
    from stg_holdings
)
, h as (
    select h.accession, h.context_id,
        trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(h.text,
            '(\s*\(\d{1,3}\))+\s*$', ''), '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'), '(\s*\(\d{1,3}\))+\s*$', ''),
            '\s+', ' ', 'g')) as heading
    from int_position_heading h join pos p using (accession, context_id)
    where h.heading_level = case when p.cik = '0001837532' then 1 else 0 end
)
, j as (
    select p.cik, p.report_date, coalesce(h.heading, '(no heading)') as heading, pr.ind
    from pos p join prod pr using (accession, context_id) left join h using (accession, context_id)
)
, agg as (
    select cik, heading, ind as prod_industry, count(*) as positions, min(report_date) as first_quarter,
        max(report_date) as last_quarter, count(distinct report_date) as quarters,
        row_number() over (partition by cik order by count(*) desc, heading, ind) as rk
    from j where lower(heading) <> lower(ind) group by 1, 2, 3
)
select cik, rk, positions, quarters, first_quarter, last_quarter, heading, prod_industry,
    (select count(*) from j where j.cik = agg.cik and lower(j.heading) <> lower(j.ind)) as fund_differing
from agg where rk <= 10 order by cik, rk
