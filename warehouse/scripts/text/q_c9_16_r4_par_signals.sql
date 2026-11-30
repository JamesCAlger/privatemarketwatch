-- C9 fix round 1 (review I1): R4 candidates (principal rows) split by what production does today (cmp_amount: kept = equal, emptied =
-- old_wrong, other), with: principal equal to the corrected cost within 1 dollar; within 1 pct; a maturity date published (int_field_corrected
-- maturity_date value_date not null); the principal's currency.
with k as (select accession, context_id, value_before as principal from int_class_value_candidate where rule like 'R4%' and field = 'principal_amount'),
c as (select accession, context_id, value as cost from int_field_corrected where field = 'cost'),
m as (select accession, context_id, value_date from int_field_corrected where field = 'maturity_date'),
cur as (select accession, context_id, currency from int_field_corrected where field = 'principal_amount'),
a as (select accession, context_id, case when outcome = 'equal' then 'production_keeps' when cause = 'old_wrong' then 'production_empties' else coalesce(outcome, '?') end as grp
      from cmp_amount where basis = 'published' and field = 'principal_amount')
select coalesce(a.grp, 'not compared') as grp, count(*) as positions
  , count(*) filter (where abs(k.principal - c.cost) <= 1) as principal_eq_cost_1usd
  , count(*) filter (where abs(k.principal - c.cost) <= 0.01 * abs(c.cost)) as principal_within_1pct_cost
  , count(*) filter (where m.value_date is not null) as maturity_published
  , count(*) filter (where cur.currency = 'USD') as usd
from k left join c using (accession, context_id) left join m using (accession, context_id) left join cur using (accession, context_id)
left join a using (accession, context_id)
group by rollup (coalesce(a.grp, 'not compared'))
order by 1 nulls last
