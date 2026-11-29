-- L11 fix round 1: published name values (int_name_corrected, published positions) that changed against the snapshot of 31c565f8, by fund
-- and field; and the corrected-basis findings now.
with b as (select accession, context_id, field, cik, value, bracket_moved from read_parquet('../scratch/2026-11-29_l11f/int_name_corrected_before.parquet') where is_published)
, a as (select accession, context_id, field, cik, value, bracket_moved from int_name_corrected where is_published)
select 'value_changed' as what, right(a.cik,4) as cik, a.field as k, count(*) as n
from a join b using (accession, context_id, field) where a.value is distinct from b.value group by all
union all
select 'bracket_moved_changed', right(a.cik,4), a.field, count(*) from a join b using (accession, context_id, field)
where a.bracket_moved is distinct from b.bracket_moved group by all
union all
select 'rows_only_one_side', '', '', (select count(*) from (select accession, context_id, field from a except select accession, context_id, field from b))
     + (select count(*) from (select accession, context_id, field from b except select accession, context_id, field from a))
union all
select 'corrected_finding ' || finding_id, right(cik,4), constraint_name, positions from int_name_corrected_finding
