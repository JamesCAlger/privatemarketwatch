-- Totals slice T12, parked fix of T1 review minor 5: macro class_text_read now sorts its two aggregated lists (conflicts,
-- superseded; held is built from them). Proof that no value changed: the two models that keep the lists
-- (int_text_class_read, int_class_corrected_page), before (snapshot of the 762c62e8 build, scratch/2026-12-01_totals_t12/snap,
-- written by scripts/slice5/snapshot_tables.py) against after (the current build), every column, with the three list
-- columns compared sorted (EXCEPT ALL both ways; expect 0 and 0); and rows whose lists are not sorted, before and after
-- (expect 0 after). The third caller, int_class_read_basis, keeps no list column: it is compared row for row, with every
-- other table, by scripts/slice5/compare_snapshots.py. Read-only. Run from warehouse/.
with b_read as (select * replace (list_sort(conflicts) as conflicts, list_sort(superseded) as superseded, list_sort(held) as held)
                from read_parquet('../scratch/2026-12-01_totals_t12/snap/int_text_class_read_before.parquet'))
, a_read as (select * replace (list_sort(conflicts) as conflicts, list_sort(superseded) as superseded, list_sort(held) as held)
             from main.int_text_class_read)
, b_page as (select * replace (list_sort(conflicts) as conflicts, list_sort(superseded) as superseded, list_sort(held) as held)
             from read_parquet('../scratch/2026-12-01_totals_t12/snap/int_class_corrected_page_before.parquet'))
, a_page as (select * replace (list_sort(conflicts) as conflicts, list_sort(superseded) as superseded, list_sort(held) as held)
             from main.int_class_corrected_page)
select 'int_text_class_read' as model
    , (select count(*) from (select * from b_read except all select * from a_read)) as only_before
    , (select count(*) from (select * from a_read except all select * from b_read)) as only_after
    , (select count(*) from main.int_text_class_read) as rows_after
    , (select count(*) from main.int_text_class_read
       where conflicts is distinct from list_sort(conflicts) or superseded is distinct from list_sort(superseded)) as unsorted_after
    , (select count(*) from read_parquet('../scratch/2026-12-01_totals_t12/snap/int_text_class_read_before.parquet')
       where conflicts is distinct from list_sort(conflicts) or superseded is distinct from list_sort(superseded)) as unsorted_before
union all
select 'int_class_corrected_page'
    , (select count(*) from (select * from b_page except all select * from a_page))
    , (select count(*) from (select * from a_page except all select * from b_page))
    , (select count(*) from main.int_class_corrected_page)
    , (select count(*) from main.int_class_corrected_page
       where conflicts is distinct from list_sort(conflicts) or superseded is distinct from list_sort(superseded))
    , (select count(*) from read_parquet('../scratch/2026-12-01_totals_t12/snap/int_class_corrected_page_before.parquet')
       where conflicts is distinct from list_sort(conflicts) or superseded is distinct from list_sort(superseded))
