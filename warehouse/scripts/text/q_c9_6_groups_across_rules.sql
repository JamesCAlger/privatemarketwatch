-- C9: the four row groups of baseline section 6 (identified exactly as q_c0_6_slice_c_groups.sql) against the C9 candidates: per group, the
-- rule key(s) a position is a candidate of (joined with '+'; 'none' = no candidate) and the category the class gives it. Diagnostic only.
with g1 as (
  select 'g1_d17_166' grp, accession, context_id from cmp_amount
  where basis = 'published' and field = 'principal_amount' and cause = 'owner_review'
),
g2 as (
  select 'g2_pik_only_406' grp, accession, context_id from cmp_rate
  where basis = 'published' and field = 'interest_rate' and cause_detail = 'printed_rate_type_and_loan_class_not_read'
),
g3 as (
  select 'g3_ares_893' grp, r.accession, r.context_id
  from int_text_rate_read r
  join (select distinct accession, context_id, production_context_id from cmp_row_set where side = 'both' and basis = 'published') s
    on s.accession = r.accession and s.context_id = r.context_id
  join stg_holdings h on h.accession_number = s.accession and h.src_context_id = coalesce(s.production_context_id, s.context_id)
  where r.is_published and r.all_in_source = 'pik_coupon' and r.all_in_rate is not null and h.interest_rate is null
    and h.asset_category in ('EQUITY_PREFERRED', 'EQUITY_COMMON', 'FUND')
),
g4 as (
  select 'g4_clo_units_14' grp, accession, context_id from cmp_amount
  where basis = 'published' and field = 'principal_amount' and cause = 'old_wrong' and cause_detail = 'principal_emptied_before_section_reclass'
),
g as (select distinct * from (select * from g1 union all select * from g2 union all select * from g3 union all select * from g4)),
k as (select accession, context_id, string_agg(distinct rule, '+' order by rule) as rules from int_class_value_candidate group by all),
p as (select accession, context_id, category from int_class_position)
select g.grp, coalesce(k.rules, 'none') as rules, coalesce(p.category, '(none)') as category, count(*) as positions
from g left join k using (accession, context_id) left join p using (accession, context_id)
group by all order by 1, 4 desc
