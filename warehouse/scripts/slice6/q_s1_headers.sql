-- Slice 6 S1: every header text (with sub-header and signature) that names a maturity, per fund, with the table kinds
-- (int_page_schedule.table_signature present or not), tables and filings. Shows whether one global header pattern fits.
select s.cik, c.header_text, c.sub_header_text, c.header_signature
     , count(*) as columns, count(distinct c.accession) as filings
     , min(s.report_date) as first_date, max(s.report_date) as last_date
     , count(*) filter (where s.table_signature is null) as tables_no_signature
from main.int_page_column c
join main.int_page_schedule s on s.accession = c.accession and s.table_index = c.table_index
where regexp_matches(lower(coalesce(c.header_text, '') || ' ' || coalesce(c.sub_header_text, '')), 'matur')
group by all order by 1, columns desc
