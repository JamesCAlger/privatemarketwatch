-- T10: fact_fund_period rows with no block or no published row of this layer, or no filed total. Read-only.
select f.cik, f.report_date, f.has_positions, f.investments_at_fair_value_filed, f.published_fair_value
    , (select count(*) from int_block_check b where b.cik = f.cik and b.report_date = f.report_date) as blocks
    , (select count(*) from int_row_corrected r where r.cik = f.cik and r.report_date = f.report_date and r.is_published and r.role = 'position') as rows_pub
    , (select count(*) from int_source_row s where s.cik = f.cik and s.report_date = f.report_date) as source_rows
from fact_fund_period f
where f.investments_at_fair_value_filed is null
   or not exists (select 1 from int_block_check b where b.cik = f.cik and b.report_date = f.report_date)
order by 1, 2
