-- C0 section 4: values of the single-axis class contexts (the context carries exactly one axis, InvestmentTypeAxis or FinancialInstrumentAxis, instant at the filing's report date, concept us-gaap:InvestmentOwnedAtFairValue) for each fund's latest two quarters: axis, member, value (the largest of the facts on the context), the smallest, and the number of facts. More than one fact on a context is the same value filed twice (the largest and smallest show whether they differ); summing them would double count. The cost fact (InvestmentOwnedAtCost) on the same context is beside it. Rows are members; sums and the comparison with the fund's total are in q_c0_4c.
with a as (select cik, accession, max(report_date) rd from int_text_name_read group by all),
lq as (select cik, rd, dense_rank() over (partition by cik order by rd desc) rk, accession from a),
cm as (select accession, context_id, regexp_extract(axis, '[^:]+$') axis, regexp_extract(member, '[^:]+$') member from stg_filed_context_member),
one as (select accession, context_id, any_value(axis) axis, any_value(member) member from cm group by accession, context_id having count(*) = 1),
t as (
  select lq.cik, lq.rd, lq.rk, one.axis, one.member, ctx.context_id, ctx.accession
  from lq join one using (accession) join stg_filed_context ctx using (accession, context_id)
  where lq.rk <= 2 and one.axis in ('InvestmentTypeAxis', 'FinancialInstrumentAxis') and ctx.period_type = 'instant' and ctx.instant_date = lq.rd
)
select t.cik, t.rd as report_date, t.axis, t.member,
       max(f.value_numeric) filter (where f.concept = 'us-gaap:InvestmentOwnedAtFairValue') as fair_value,
       min(f.value_numeric) filter (where f.concept = 'us-gaap:InvestmentOwnedAtFairValue') as fair_value_min,
       count(*) filter (where f.concept = 'us-gaap:InvestmentOwnedAtFairValue') as fair_value_facts,
       max(f.value_numeric) filter (where f.concept = 'us-gaap:InvestmentOwnedAtCost') as cost
from t join stg_filed_fact f using (accession, context_id)
group by t.cik, t.rd, t.axis, t.member
having count(*) filter (where f.concept = 'us-gaap:InvestmentOwnedAtFairValue') > 0
order by t.cik, t.rd desc, t.axis, fair_value desc
