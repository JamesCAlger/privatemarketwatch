with g1 as (
  select 'g1_d17_unit_principals' grp, accession, context_id from cmp_amount
  where basis = 'published' and field = 'principal_amount' and cause = 'owner_review'
),
g2 as (
  select 'g2_pik_only_rates' grp, accession, context_id from cmp_rate
  where basis = 'published' and field = 'interest_rate' and cause_detail = 'printed_rate_type_and_loan_class_not_read'
),
g3 as (
  select 'g3_pik_coupon_all_in_on_equity' grp, r.accession, r.context_id
  from int_text_rate_read r
  join (select distinct accession, context_id, production_context_id from cmp_row_set where side = 'both' and basis = 'published') s
    on s.accession = r.accession and s.context_id = r.context_id
  join stg_holdings h on h.accession_number = s.accession and h.src_context_id = coalesce(s.production_context_id, s.context_id)
  where r.is_published and r.all_in_source = 'pik_coupon' and r.all_in_rate is not null and h.interest_rate is null
    and h.asset_category in ('EQUITY_PREFERRED', 'EQUITY_COMMON', 'FUND')
),
g4 as (
  select 'g4_clo_units_principal_emptied' grp, accession, context_id from cmp_amount
  where basis = 'published' and field = 'principal_amount' and cause = 'old_wrong' and cause_detail = 'principal_emptied_before_section_reclass'
),
g as (select distinct * from (select * from g1 union all select * from g2 union all select * from g3 union all select * from g4)),
cat as (select accession, context_id, any_value(cik) cik, any_value(category) category, any_value(family) as family, any_value(category_source) src from int_text_class_constraint group by 1,2),
k as (select accession, context_id, constraint_name, result, reason from int_text_class_constraint where constraint_name in ('K1','K2','K3','K4','K5','K6','K7','K8','K9','K10'))
select g.grp, coalesce(c.family, '(not in read)') as family, coalesce(c.category, '(not in read)') category, count(*) positions,
  count(*) filter (where k4.result='fail') k4_fail,
  count(*) filter (where k3.reason='preferred_with_rate') k3_preferred_with_rate,
  count(*) filter (where k1.result='fail') k1_fail,
  count(*) filter (where k1.result='pass') k1_pass,
  count(*) filter (where k8.reason is not null) k8_listed
from g left join cat c using (accession, context_id)
left join k k4 on k4.accession=g.accession and k4.context_id=g.context_id and k4.constraint_name='K4'
left join k k3 on k3.accession=g.accession and k3.context_id=g.context_id and k3.constraint_name='K3'
left join k k1 on k1.accession=g.accession and k1.context_id=g.context_id and k1.constraint_name='K1'
left join k k8 on k8.accession=g.accession and k8.context_id=g.context_id and k8.constraint_name='K8'
group by all order by 1, 4 desc
