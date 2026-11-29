-- C9 R1: how the 166 unit-count principals of D17 (cmp_amount, basis published, field principal_amount, cause owner_review; the same
-- definition as q_c0_6_slice_c_groups.sql) fall across the sub-rules R1a to R1d, by fund and cmp cause detail; 'none' = not a candidate
-- (with the reason: a zero principal, or a family other than equity or fund). Diagnostic only: production is not read by the models.
with g as (
  select distinct accession, context_id, cik, cause_detail from cmp_amount
  where basis = 'published' and field = 'principal_amount' and cause = 'owner_review'
),
k as (select distinct accession, context_id, rule from int_class_value_candidate where rule like 'R1%'),
p as (select accession, context_id, category from int_class_position),
pr as (select accession, context_id, value from int_field_corrected where field = 'principal_amount')
select g.cik, g.cause_detail, coalesce(k.rule, 'none') as sub_rule
  , case when k.rule is null then coalesce(p.category, '(no category)') || case when coalesce(pr.value, 0) = 0 then ' / zero or no principal' else '' end end as why_none
  , count(*) as positions
from g left join k using (accession, context_id) left join p using (accession, context_id) left join pr using (accession, context_id)
group by all
union all
select 'all', '', coalesce(k.rule, 'none'), '', count(*)
from g left join k using (accession, context_id)
group by all
order by 1, 3, 2
