-- C0 section 4: per fund and quarter, class-axis members (single-axis instant contexts with an InvestmentOwnedAtFairValue fact) that carry exactly the same non-zero value as another member of the same axis. Two names for one amount: a sum over every member would count it twice. Lists the quarters where q_c0_4c differs from the warehouse.
with a as (select cik, accession, max(report_date) rd from int_text_name_read group by all),
cm as (select accession, context_id, regexp_extract(axis, '[^:]+$') axis, regexp_extract(member, '[^:]+$') member from stg_filed_context_member),
one as (select accession, context_id, any_value(axis) axis, any_value(member) member from cm group by accession, context_id having count(*) = 1),
v as (
  select a.cik, a.rd, one.axis, one.member, max(f.value_numeric) val
  from a join one using (accession) join stg_filed_context ctx using (accession, context_id) join stg_filed_fact f using (accession, context_id)
  where ctx.period_type = 'instant' and ctx.instant_date = a.rd and f.concept = 'us-gaap:InvestmentOwnedAtFairValue' and one.axis in ('InvestmentTypeAxis', 'FinancialInstrumentAxis')
  group by a.cik, a.rd, one.axis, one.member, ctx.context_id
)
select cik, rd as report_date, axis, val as value, string_agg(member, ' = ' order by member) as members
from v where val <> 0 group by cik, rd, axis, val having count(distinct member) > 1 order by cik, rd, axis, val desc
