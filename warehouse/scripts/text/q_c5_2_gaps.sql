-- C5: fund-quarters by comparability (previous report date present in the read; a gap of more than one quarter is not compared)
with q as (select distinct cik, report_date from int_text_class_read where is_published),
l as (select cik, report_date, lag(report_date) over (partition by cik order by report_date) as prev from q)
select cik, count(*) as fund_quarters,
  count(*) filter (where prev is null) as first_quarter,
  count(*) filter (where prev is not null and date_diff('month', prev, report_date) <= 3) as comparable,
  count(*) filter (where prev is not null and date_diff('month', prev, report_date) > 3) as gap_larger_than_one_quarter
from l group by 1 order by 1
