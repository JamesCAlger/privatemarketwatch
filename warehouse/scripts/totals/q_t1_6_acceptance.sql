-- To re-run (the snapshots were not kept; T2 note): in a separate worktree, check out afb2e83c, run the full build
-- (.\warehouse\dbt.ps1 build --threads 2), then from the repository root
-- warehouse\.venv\Scripts\python.exe warehouse\scripts\slice5\snapshot_tables.py scratch\2026-11-30_totals_t1\snap before
-- ; check out 4c72e51f (or later), build again, and run the same command with 'after'. Then run this file from warehouse/.
-- Task T1 acceptance, row by row, on the before and after snapshots (scratch/2026-11-30_totals_t1/snap, taken with
-- scripts/slice5/snapshot_tables.py from target/warehouse.duckdb at afb2e83c and after the full build). EXCEPT ALL both
-- ways. Every check should give 0 in both directions, except the column-limited ones, which say which columns are left
-- out. Run from warehouse/. Read-only.
with
sb as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_source_row_before.parquet'))
, sa as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_source_row_after.parquet'))
, rb as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_row_corrected_before.parquet'))
, ra as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_row_corrected_after.parquet'))
, cb as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/cmp_row_set_before.parquet'))
, ca as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/cmp_row_set_after.parquet'))
, fb as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_field_corrected_before.parquet'))
, fa as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_field_corrected_after.parquet'))
, tb as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_application_before.parquet'))
, ta as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_application_after.parquet'))
select 'a1 int_source_row published rows, all columns' as check_,
    (select count(*) from (select * from sb where is_published except all select * from sa where is_published)) as only_before,
    (select count(*) from (select * from sa where is_published except all select * from sb where is_published)) as only_after
union all select 'a2 int_source_row rows that changed and are published (either side)',
    (select count(*) from (select * from sb except all select * from sa) where is_published),
    (select count(*) from (select * from sa except all select * from sb) where is_published)
union all select 'a3 int_source_row changed rows: before not_schedule/1, after aggregate/10',
    (select count(*) from (select * from sb except all select * from sa) where role = 'not_schedule' and role_rule = 1),
    (select count(*) from (select * from sa except all select * from sb) where role = 'aggregate' and role_rule = 10)
union all select 'b1 int_row_corrected published rows, all columns except role_filed, role_rule_filed',
    (select count(*) from (select * exclude (role_filed, role_rule_filed) from rb where is_published
        except all select * exclude (role_filed, role_rule_filed) from ra where is_published)),
    (select count(*) from (select * exclude (role_filed, role_rule_filed) from ra where is_published
        except all select * exclude (role_filed, role_rule_filed) from rb where is_published))
union all select 'b2 int_row_corrected rows differing in any column',
    (select count(*) from (select * from rb except all select * from ra)),
    (select count(*) from (select * from ra except all select * from rb))
union all select 'b3 int_field_corrected (published values), all columns',
    (select count(*) from (select * from fb except all select * from fa)),
    (select count(*) from (select * from fa except all select * from fb))
union all select 'c1 cmp_row_set, all columns except role, role_rule, rule_id, reason',
    (select count(*) from (select * exclude (role, role_rule, rule_id, reason) from cb
        except all select * exclude (role, role_rule, rule_id, reason) from ca)),
    (select count(*) from (select * exclude (role, role_rule, rule_id, reason) from ca
        except all select * exclude (role, role_rule, rule_id, reason) from cb))
union all select 'c2 cmp_row_set rows differing in any column',
    (select count(*) from (select * from cb except all select * from ca)),
    (select count(*) from (select * from ca except all select * from cb))
union all select 'd1 int_correction_application, all columns except target_role',
    (select count(*) from (select * exclude (target_role) from tb except all select * exclude (target_role) from ta)),
    (select count(*) from (select * exclude (target_role) from ta except all select * exclude (target_role) from tb))
union all select 'e1 unresolved rows (before, after)',
    (select count(*) from sb where role = 'unresolved'), (select count(*) from sa where role = 'unresolved')
union all select 'e2 rule 10 rows whose role is not aggregate (after; the cross-check does not apply, ruling R0)',
    null, (select count(*) from sa where role_rule = 10 and role <> 'aggregate')
union all select 'd2 int_correction_screen, all columns except target_role',
    (select count(*) from (select * exclude (target_role) from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_screen_before.parquet')
        except all select * exclude (target_role) from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_screen_after.parquet'))),
    (select count(*) from (select * exclude (target_role) from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_screen_after.parquet')
        except all select * exclude (target_role) from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_screen_before.parquet')))
union all select 'd3 int_correction_target, all columns except target_role',
    (select count(*) from (select * exclude (target_role) from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_target_before.parquet')
        except all select * exclude (target_role) from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_target_after.parquet'))),
    (select count(*) from (select * exclude (target_role) from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_target_after.parquet')
        except all select * exclude (target_role) from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_correction_target_before.parquet')))
