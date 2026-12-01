-- T3 records: int_page_total_row per fund by status and label_kind (all filings), and the findings per fund and
-- status (int_page_total_row_finding). Read-only.
select 'rows' as what, cik, status, label_kind, count(*) n, count(distinct accession) filings
from int_page_total_row group by all
union all
select 'findings', cik, status, null, count(*), sum(printed_rows)
from int_page_total_row_finding group by all
order by 1 desc, 2, 3, 4
