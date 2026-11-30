-- of the 893 Ares preferred-dividend rows (same definition as q_c0_6): how many are non-preferred equity (a rate on common or unspecified equity) and which constraint sees them
with g3 as (
  select r.accession, r.context_id from int_text_rate_read r
  join (select distinct accession, context_id, production_context_id from cmp_row_set where side = 'both' and basis = 'published') s on s.accession = r.accession and s.context_id = r.context_id
  join stg_holdings h on h.accession_number = s.accession and h.src_context_id = coalesce(s.production_context_id, s.context_id)
  where r.is_published and r.all_in_source = 'pik_coupon' and r.all_in_rate is not null and h.interest_rate is null and h.asset_category in ('EQUITY_PREFERRED', 'EQUITY_COMMON', 'FUND'))
select c.category, count(distinct g3.accession||g3.context_id) n,
  count(distinct g3.accession||g3.context_id) filter (where k.constraint_name in ('K2','K4','K6','K7') and k.result='fail') any_fail_k2467,
  count(distinct g3.accession||g3.context_id) filter (where k.constraint_name='K3' and k.reason like 'preferred_with_rate%') k3
from g3 join int_text_class_constraint k using (accession, context_id)
join (select accession, context_id, any_value(category) category from int_text_class_constraint group by 1,2) c using (accession, context_id)
group by 1 order by 2 desc
