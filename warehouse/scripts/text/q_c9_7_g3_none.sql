-- C9 R3: the Ares 893 rows (as q_c0_6) that are no C9 candidate: their corrected interest_rate and pik_rate status and reason, and
-- whether a rate tag is filed. Explains why R3 does not reach them.
with g3 as (
  select r.accession, r.context_id, r.pik_rate as text_pik, r.all_in_rate as text_all_in
  from int_text_rate_read r
  join (select distinct accession, context_id, production_context_id from cmp_row_set where side = 'both' and basis = 'published') s
    on s.accession = r.accession and s.context_id = r.context_id
  join stg_holdings h on h.accession_number = s.accession and h.src_context_id = coalesce(s.production_context_id, s.context_id)
  where r.is_published and r.all_in_source = 'pik_coupon' and r.all_in_rate is not null and h.interest_rate is null
    and h.asset_category in ('EQUITY_PREFERRED', 'EQUITY_COMMON', 'FUND')
),
n as (select g3.* from g3 anti join int_class_value_candidate k using (accession, context_id)),
f as (select * from int_field_corrected where field in ('interest_rate', 'pik_rate', 'spread'))
select f.field, f.status, f.reason, f.value is null as value_null, count(*) as n_rows, min(n.accession || '|' || n.context_id) as example
from n join f using (accession, context_id)
group by all order by 1, 5 desc
