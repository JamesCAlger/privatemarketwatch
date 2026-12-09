-- Slice I task I1: heading keys at each fund's industry level (Apollo 1, the others 0), published positions only. The key is
-- int_page_heading.norm_text (macro page_heading_key: lower case, 'continued' and bracketed marks of 1 to 3 characters and
-- all white space removed), the key the industry_heading rule's not_industry entries match. Per key: positions, first and
-- last quarter, distinct raw texts and one example. Read only.
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published
)
select p.cik, h.heading_level, ph.norm_text as heading_key, count(*) as positions
    , min(p.report_date) as first_quarter, max(p.report_date) as last_quarter
    , count(distinct h.text) as raw_forms, min(h.text) as example
from int_position_heading h
join pos p using (accession, context_id)
join int_page_heading ph on ph.accession = h.accession and ph.row_index = h.heading_row_index
where h.heading_level = case when p.cik = '0001837532' then 1 else 0 end
group by all
order by p.cik, positions desc
