-- T10: fund-dates in fact_fund_period against fund-dates with blocks (int_block_check) and with this layer's published
-- rows (int_row_corrected). Read-only.
with f as (select cik, report_date, investments_at_fair_value_filed is not null as has_filed, has_positions from fact_fund_period)
, b as (select cik, report_date, count(*) as blocks from int_block_check group by 1, 2)
, r as (select cik, report_date, count(*) as rows_pub from int_row_corrected where is_published and role = 'position' group by 1, 2)
select coalesce(f.cik, b.cik, r.cik) as cik
    , count(*) as fund_dates
    , count(*) filter (where f.cik is not null) as in_mart
    , count(*) filter (where b.cik is not null) as with_blocks
    , count(*) filter (where r.cik is not null) as with_rows
    , count(*) filter (where f.cik is not null and b.cik is not null) as mart_and_blocks
    , count(*) filter (where f.cik is null and b.cik is not null) as blocks_not_in_mart
    , count(*) filter (where f.cik is not null and r.cik is null) as mart_no_rows
    , count(*) filter (where f.cik is not null and not f.has_filed) as mart_no_filed
    , list(coalesce(f.report_date, b.report_date, r.report_date) order by 1) filter (where f.cik is null) as dates_not_in_mart
from f full join b on b.cik = f.cik and b.report_date = f.report_date
full join r on r.cik = coalesce(f.cik, b.cik) and r.report_date = coalesce(f.report_date, b.report_date)
group by 1 order by 1
