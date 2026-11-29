-- L11 part B: corrected-basis finding and listing ids before (snapshot of 3d92917f) and after.
select 'finding_before' as what, finding_id as id, constraint_name as k, positions as n from read_parquet('../scratch/2026-11-29_l11b/int_name_corrected_finding_before.parquet')
union all select 'finding_after', finding_id, constraint_name, positions from int_name_corrected_finding
union all select 'listing_before', unit_key, unit_kind, rows_in_unit from read_parquet('../scratch/2026-11-29_l11b/int_name_corrected_listing_before.parquet')
union all select 'listing_after', unit_key, unit_kind, rows_in_unit from int_name_corrected_listing
order by 1
