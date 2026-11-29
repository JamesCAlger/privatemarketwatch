-- C9: what a signature would move in the comparison with production. For every candidate row (rule, field) the cmp row of the same
-- position and field (basis published; cmp_amount for amounts, cmp_rate for rates): outcome, cause and detail today, and whether the
-- candidate's value_after would equal production's value (to the dollar for amounts, 0.005 for rates). 'not compared' = no cmp row
-- (the quarter is excluded or the position is not on both sides). Diagnostic only.
with k as (select * from int_class_value_candidate),
a as (
  select accession, context_id, field, outcome, cause, cause_detail, value_production from cmp_amount where basis = 'published'
  union all
  select accession, context_id, field, outcome, cause, cause_detail, value_production from cmp_rate where basis = 'published'
)
select k.rule, k.field, coalesce(a.outcome, 'not compared') as outcome, coalesce(a.cause, '-') as cause, coalesce(a.cause_detail, '-') as cause_detail
  , count(*) as candidate_rows
  , count(*) filter (where a.outcome is not null and (
        (k.value_after is null and a.value_production is null)
        or abs(k.value_after - a.value_production) < case when k.field like 'principal%' then 1 else 0.005 end)) as after_equals_production
from k left join a using (accession, context_id, field)
group by all
order by 1, 2, 6 desc
