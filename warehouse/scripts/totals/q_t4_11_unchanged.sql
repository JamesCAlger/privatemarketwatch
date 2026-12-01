-- T4: tables that must not move, old (snapshot at 5b6056eb, scratch/2026-11-30_totals_t4/snap) against new, EXCEPT ALL
-- both ways on all columns. Measured 2026-11-30 after the full build: 0 / 0 for every table. Read-only. Run from warehouse/.
select 'int_page_total_row' as t, (select count(*) from (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_page_total_row_before.parquet') except all select * from int_page_total_row)) as only_before, (select count(*) from (select * from int_page_total_row except all select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_page_total_row_before.parquet'))) as only_after
union all
select 'int_aggregate' as t, (select count(*) from (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_aggregate_before.parquet') except all select * from int_aggregate)) as only_before, (select count(*) from (select * from int_aggregate except all select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_aggregate_before.parquet'))) as only_after
union all
select 'int_source_row' as t, (select count(*) from (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_source_row_before.parquet') except all select * from int_source_row)) as only_before, (select count(*) from (select * from int_source_row except all select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_source_row_before.parquet'))) as only_after
union all
select 'int_row_corrected' as t, (select count(*) from (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_row_corrected_before.parquet') except all select * from int_row_corrected)) as only_before, (select count(*) from (select * from int_row_corrected except all select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_row_corrected_before.parquet'))) as only_after
union all
select 'int_field_corrected' as t, (select count(*) from (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_field_corrected_before.parquet') except all select * from int_field_corrected)) as only_before, (select count(*) from (select * from int_field_corrected except all select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_field_corrected_before.parquet'))) as only_after
union all
select 'cmp_row_set' as t, (select count(*) from (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/cmp_row_set_before.parquet') except all select * from cmp_row_set)) as only_before, (select count(*) from (select * from cmp_row_set except all select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/cmp_row_set_before.parquet'))) as only_after
union all
select 'cmp_amount' as t, (select count(*) from (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/cmp_amount_before.parquet') except all select * from cmp_amount)) as only_before, (select count(*) from (select * from cmp_amount except all select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/cmp_amount_before.parquet'))) as only_after
union all
select 'cmp_rate' as t, (select count(*) from (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/cmp_rate_before.parquet') except all select * from cmp_rate)) as only_before, (select count(*) from (select * from cmp_rate except all select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/cmp_rate_before.parquet'))) as only_after
