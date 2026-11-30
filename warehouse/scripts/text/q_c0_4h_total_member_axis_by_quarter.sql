-- C0 section 4 (fix round 1): where a fund tags a total member on a class axis (member name containing Total, Portfolio or Restricted), on which axis and in which quarters (single-axis instant contexts with an InvestmentOwnedAtFairValue fact), with the value in the latest quarter present. HPS: TotalInvestmentsMember is on FinancialInstrumentAxis (without JV) in 11 quarters and on InvestmentTypeAxis (with JV) in 2025-06-30 and 2025-09-30 only.
with a as (select cik, accession, max(report_date) rd from int_text_name_read group by all),
cm as (select accession, context_id, regexp_extract(axis, '[^:]+$') axis, regexp_extract(member, '[^:]+$') member from stg_filed_context_member),
one as (select accession, context_id, any_value(axis) axis, any_value(member) member from cm group by accession, context_id having count(*) = 1),
v as (
  select a.cik, a.rd, one.axis, one.member, max(f.value_numeric) val
  from a join one using (accession) join stg_filed_context ctx using (accession, context_id) join stg_filed_fact f using (accession, context_id)
  where ctx.period_type = 'instant' and ctx.instant_date = a.rd and f.concept = 'us-gaap:InvestmentOwnedAtFairValue'
    and one.axis in ('InvestmentTypeAxis', 'FinancialInstrumentAxis') and regexp_matches(one.member, 'Total|Portfolio|Restricted')
  group by a.cik, a.rd, one.axis, one.member, ctx.context_id
)
select cik, axis, member, count(*) as n_quarters, min(rd) as first_quarter, max(rd) as last_quarter, arg_max(val, rd) as value_at_last_quarter,
       string_agg(cast(rd as varchar), ', ' order by rd) as quarters
from v group by cik, axis, member order by cik, axis, member
