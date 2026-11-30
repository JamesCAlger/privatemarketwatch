-- T7: snapshot of int_block_check before the macro refactor (run once on the 43c530b1 build), for
-- q_t7_1_identical.sql (EXCEPT ALL both ways after the refactor). Writes target/t7_int_block_check_before.parquet only.
-- Run from warehouse/.
copy (select * from int_block_check) to 'target/t7_int_block_check_before.parquet' (format parquet)
