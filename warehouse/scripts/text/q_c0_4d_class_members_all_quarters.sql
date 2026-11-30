-- C0 section 4: every member seen on a single-axis class context (InvestmentTypeAxis or FinancialInstrumentAxis, instant at the report date, with a us-gaap:InvestmentOwnedAtFairValue fact) per fund and axis, over all quarters: quarters present, first and last quarter, and the member's value at the fund's latest quarter where present. Used to read members into classes (the reading table in the baseline is the reader's, not a rule).
with a as (select cik, accession, max(report_date) rd from int_text_name_read group by all),
cm as (select accession, context_id, regexp_extract(axis, '[^:]+$') axis, regexp_extract(member, '[^:]+$') member from stg_filed_context_member),
one as (select accession, context_id, any_value(axis) axis, any_value(member) member from cm group by accession, context_id having count(*) = 1),
t as (
  select a.cik, a.rd, one.axis, one.member, max(f.value_numeric) v
  from a join one using (accession) join stg_filed_context ctx using (accession, context_id) join stg_filed_fact f using (accession, context_id)
  where one.axis in ('InvestmentTypeAxis', 'FinancialInstrumentAxis') and ctx.period_type = 'instant' and ctx.instant_date = a.rd
    and f.concept = 'us-gaap:InvestmentOwnedAtFairValue'
  group by a.cik, a.rd, one.axis, one.member, ctx.context_id
),
lq as (select cik, max(rd) lq from a group by cik)
select t.cik, t.axis, t.member, count(distinct t.rd) as n_quarters, min(t.rd) first_quarter, max(t.rd) last_quarter,
       max(t.v) filter (where t.rd = lq.lq) value_at_latest_quarter
from t join lq using (cik) group by t.cik, t.axis, t.member order by t.cik, t.axis, n_quarters desc, t.member
