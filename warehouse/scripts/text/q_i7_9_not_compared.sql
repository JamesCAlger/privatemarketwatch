-- Slice I task I7: the not_compared positions (cause production_no_row) per fund, reason and quarter (field industry_text: one row per
-- position).
select cik, not_compared, report_date, count(*) as positions
from main.cmp_industry
where field = 'industry_text' and status = 'not_compared'
group by all
order by all
