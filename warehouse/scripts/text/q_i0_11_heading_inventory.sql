-- Slice I task I0 (a): inventory of heading texts per fund and heading level (CSV docs/i0_heading_texts.csv). A text is
-- the heading with " (continued)" and trailing footnote marks removed and white space collapsed, grouped case-folded;
-- text_as_printed is its commonest cased form, printed_forms the number of distinct raw texts in the group. Per text:
-- published positions under it, first and last quarter, quarters, positions with a production row, how many of those
-- equal production's extracted_industry (case-folded), and production's commonest industry on those rows with its count.
-- Population: int_row_corrected is_published; headings: int_position_heading; production: stg_holdings.
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published
)
, prod as (
    select accession_number as accession, src_context_id as context_id, trim(regexp_replace(extracted_industry, '\s+', ' ', 'g')) as ind
    from stg_holdings
)
, h as (
    select p.cik, p.report_date, h.heading_level, h.accession, h.context_id, h.text as raw
        , trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(h.text,
            '(\s*\(\d{1,3}\))+\s*$', ''), '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'), '(\s*\(\d{1,3}\))+\s*$', ''),
            '\s+', ' ', 'g')) as clean
    from int_position_heading h join pos p using (accession, context_id)
)
, j as (
    select h.*, lower(h.clean) as k, pr.context_id is not null as has_prod, pr.ind
    from h left join prod pr using (accession, context_id)
)
, top_prod as (
    select cik, heading_level, k, ind, count(*) as n
        , row_number() over (partition by cik, heading_level, k order by count(*) desc, ind) as rk
    from j where ind is not null group by 1, 2, 3, 4
)
select j.cik, j.heading_level, mode(j.clean) as text_as_printed, count(distinct j.raw) as printed_forms,
    count(*) as positions, min(j.report_date) as first_quarter, max(j.report_date) as last_quarter,
    count(distinct j.report_date) as quarters, count(*) filter (where j.has_prod) as with_prod_row,
    count(*) filter (where lower(j.ind) = j.k) as eq_prod,
    any_value(t.ind) as prod_top_industry, any_value(t.n) as prod_top_n
from j
left join top_prod t on t.cik = j.cik and t.heading_level = j.heading_level and t.k = j.k and t.rk = 1
group by j.cik, j.heading_level, j.k
order by j.cik, j.heading_level, positions desc, text_as_printed
