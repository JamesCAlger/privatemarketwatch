-- Totals slice T12, final counts: rule 10 contexts per fund (int_source_row); aggregates per fund and level
-- (int_aggregate, with twins); printed total rows per fund and status (int_page_total_row); findings of the total rows.
-- Read-only. Run from warehouse/.
select 'rule10' as part, cik, null as k, count(*) as n
from main.int_source_row where role_rule = 10 group by all
union all
select 'aggregate_level', cik, level, count(*) from main.int_aggregate group by all
union all
select 'aggregate_twins', cik, null, count(*) from main.int_aggregate where twin_of is not null group by all
union all
select 'aggregate_all', cik, null, count(*) from main.int_aggregate group by all
union all
select 'total_row_status', cik, status, count(*) from main.int_page_total_row group by all
union all
select 'total_row_all', cik, null, count(*) from main.int_page_total_row group by all
union all
select 'total_row_finding', cik, status, count(*) from main.int_page_total_row_finding group by all
order by part, cik, k
