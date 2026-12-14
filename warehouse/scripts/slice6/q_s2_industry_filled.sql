-- Slice 6: published positions with a filled industry while the read's status says not an industry: by fund, kind of
-- non-industry heading, where the fill came from, with an example.
select c.cik, c.status, c.not_industry_kind, r.industry_fill_source, c.grade
     , count(*) as positions, count(distinct c.report_date) as dates
     , any_value(coalesce(c.heading_text_printed, '') || ' => ' || c.industry_filled) as example
from main.int_industry_corrected c
join main.int_industry_read r using (accession, context_id)
where c.status in ('not_industry', 'label_not_industry') and c.industry_filled is not null
group by all order by positions desc
