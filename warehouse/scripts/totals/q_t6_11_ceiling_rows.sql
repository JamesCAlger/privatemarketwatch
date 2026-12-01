-- T6: the stored rows of the three T6 warning tests (store_failures), to read over_ceiling. Read-only. Run from warehouse/
-- after a build.
select 'not_tied' as test, cik, null as kind, blocks as n, ceiling, over_ceiling, null as dates
from main_dbt_test__audit.baseline_int_block_not_tied
union all
select 'layout', cik, null, layouts, ceiling, over_ceiling, null from main_dbt_test__audit.baseline_int_block_layout_not_described
union all
select 'agreement', cik, kind, fund_quarters, ceiling, over_ceiling, cast(report_dates as varchar)
from main_dbt_test__audit.baseline_int_block_check_fund_agreement
order by 1, 2, 3
