-- Row coverage (2026-12-01): every int_row_coverage_finding, then int_row_coverage's rows, fair value and dates per fund
-- and coverage grade. Run with scripts/slice5/run_sql_db.py target/warehouse.duckdb <this file> 60.
select 'finding' as what, cik, cast(report_date as varchar) as report_date, rows, round(cast(fair_value as double) / 1e6, 2) as fv_m,
       rows_without_value, rows_not_placed, array_to_string(example_rows[1:2], ' ; ') as examples
from int_row_coverage_finding
union all
select 'grade', cik, coverage, count(*), round(sum(cast(fair_value as double)) / 1e6, 1), count(distinct report_date), null, null
from int_row_coverage group by cik, coverage
order by 1, 2, 3
