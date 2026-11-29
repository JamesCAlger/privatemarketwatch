-- L11 part B: cmp_name rows of the 60 positions placed after corrections: result and cause per fund and field (before: snapshot of 3d92917f).
with sixty as (select accession, context_id from int_name_corrected_page_cell where placement_status = 'one_row')
, a as (select c.* from cmp_name c join sixty s using (accession, context_id))
, b as (select c.* from read_parquet('../scratch/2026-11-29_l11b/cmp_name_before.parquet') c join sixty s using (accession, context_id))
select right(a.cik,4) as cik, a.field, b.result as old_result, b.cause as old_cause, a.result, a.cause, count(*) as n
from a left join b using (accession, context_id, field)
group by all order by 1, 2, 3, 4, 5, 6
