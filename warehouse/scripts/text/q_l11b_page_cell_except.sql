-- L11 part B: int_page_name_cell before (snapshot of 3d92917f, scratch/2026-11-29_l11b) against after the move into macro page_name_read.
-- Row counts both ways and the rows of each side that the other lacks (except all keeps duplicates; null-safe).
with b as (select * from read_parquet('../scratch/2026-11-29_l11b/int_page_name_cell_before.parquet'))
, a as (select * from int_page_name_cell)
select 'rows_before' as what, count(*) as n from b
union all select 'rows_after', count(*) from a
union all select 'before_except_after', count(*) from (select * from b except all select * from a)
union all select 'after_except_before', count(*) from (select * from a except all select * from b)
