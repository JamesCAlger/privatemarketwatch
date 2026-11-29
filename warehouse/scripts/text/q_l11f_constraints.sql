-- L11 fix round 1: read constraint results N4, N5, N8 per fund, before (snapshot of 31c565f8) and after; rows not applicable with reason
-- label_unparsed_listed; corrected-basis constraint failures and not-applicable-listed rows.
with b as (select cik, constraint_name, result, coalesce(reason = 'label_unparsed_listed', false) as listed, count(*) n
           from read_parquet('../scratch/2026-11-29_l11f/int_text_name_constraint_before.parquet')
           where constraint_name in ('N4_issuer_page_label', 'N5_instrument_page_label', 'N8_carried_issuer_label') group by all)
, a as (select cik, constraint_name, result, coalesce(reason = 'label_unparsed_listed', false) as listed, count(*) n
        from int_text_name_constraint
        where constraint_name in ('N4_issuer_page_label', 'N5_instrument_page_label', 'N8_carried_issuer_label') group by all)
select 'read' as basis, right(coalesce(a.cik, b.cik),4) as cik, coalesce(a.constraint_name, b.constraint_name) as k, coalesce(a.result, b.result) as result,
       coalesce(a.listed, b.listed) as listed, b.n as old, a.n as new
from a full join b using (cik, constraint_name, result, listed) where a.n is distinct from b.n
union all
select 'corrected', right(cik,4), constraint_name, result, coalesce(reason = 'label_unparsed_listed', false), null, count(*)
from int_name_corrected_constraint where result = 'fail' or reason = 'label_unparsed_listed' group by all
order by 1, 2, 3, 4, 5
