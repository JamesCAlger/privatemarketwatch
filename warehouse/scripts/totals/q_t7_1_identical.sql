-- T7: int_block_check after the move of its logic into the macro block_check, against the snapshot of the T6 build
-- (q_t7_0_snapshot.sql, target/t7_int_block_check_before.parquet): rows only in the new table, rows only in the old one
-- (EXCEPT ALL both ways, every column), and the two row counts. Both differences must be 0. Read-only. Run from warehouse/.
with old as (select * from read_parquet('target/t7_int_block_check_before.parquet'))
, new as (select * from int_block_check)
select 'only_new' as side, count(*) as n from (select * from new except all select * from old)
union all
select 'only_old', count(*) from (select * from old except all select * from new)
union all
select 'rows_new', count(*) from new
union all
select 'rows_old', count(*) from old
union all
-- columns: name, type and position must be the same (0 differences). Parquet has no HUGEINT, so the snapshot holds
-- schedule_seq (HUGEINT in the table) as DOUBLE; that one type is compared as HUGEINT on both sides.
select 'column_differences', count(*) from (
    (select column_name, column_type, row_number() over () as pos from (describe select * from int_block_check)
     except select column_name, column_type, row_number() over () from (describe select * replace (cast(schedule_seq as hugeint) as schedule_seq)
         from read_parquet('target/t7_int_block_check_before.parquet')))
    union all
    (select column_name, column_type, row_number() over () from (describe select * replace (cast(schedule_seq as hugeint) as schedule_seq)
         from read_parquet('target/t7_int_block_check_before.parquet'))
     except select column_name, column_type, row_number() over () as pos from (describe select * from int_block_check))
)
