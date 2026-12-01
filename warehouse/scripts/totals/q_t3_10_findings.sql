-- T3 records: the findings of int_page_total_row_finding per fund, status and year, with two example keys. Read-only.
select cik, status, year(report_date) yr, count(*) findings, sum(printed_rows) printed_rows,
  count(*) filter (where finding_key like 'label:%') by_label, count(*) filter (where finding_key like 'identifier:%') by_identifier,
  count(*) filter (where finding_key like 'members:%') by_members, list(finding_key order by finding_key)[1:2] examples
from int_page_total_row_finding group by all order by cik, status, yr
