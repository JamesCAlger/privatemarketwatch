-- C5: quarters per fund in the CI fixture database, and freshness rows there
select 'quarters' as what, cik as k, count(distinct report_date) as n from int_text_class_read group by cik
union all select 'freshness_rows', 'all', count(*) from int_text_class_freshness
