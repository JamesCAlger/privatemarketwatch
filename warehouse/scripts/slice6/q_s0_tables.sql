-- Slice 6 S0: the tables and views of the last full build, with row counts estimated by the catalogue.
select table_name, estimated_size as rows_est, column_count
from duckdb_tables() where schema_name = 'main'
union all
select view_name, null, column_count from duckdb_views() where schema_name = 'main' and not internal
order by 1
