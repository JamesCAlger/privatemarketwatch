-- T3 records: int_page_total_row on each fund's latest two filings, per fund, date, status and label_kind. Read-only.
with acc as (
  select accession from (
    select accession, dense_rank() over (partition by cik order by report_date desc) rk
    from (select distinct cik, report_date, accession from int_page_total_row)
  ) where rk <= 2
)
select cik, report_date, status, label_kind, count(*) n
from int_page_total_row semi join acc using (accession)
group by all order by cik, report_date desc, status, label_kind
