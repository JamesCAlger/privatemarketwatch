-- C0 section 4: contexts that carry a member on a class-naming axis (InvestmentTypeAxis, FinancialInstrumentAxis, FairValueByAssetClassAxis), per fund, axis, and the full set of axes on the context (a context with a second axis is a breakdown of a breakdown), by period type: filings, contexts, distinct members, facts, and the concept InvestmentOwnedAtFairValue present or not. Filings = the fund's filings in the text read (int_text_name_read).
with a as (select distinct cik, accession from int_text_name_read),
cm as (select m.accession, m.context_id, regexp_extract(m.axis, '[^:]+$') axis, regexp_extract(m.member, '[^:]+$') member from stg_filed_context_member m),
sig as (select accession, context_id, string_agg(axis, ' + ' order by axis) axes, count(*) n_axes from cm group by all),
c as (
  select a.cik, cm.axis, sig.axes, sig.n_axes, ctx.period_type, cm.accession, cm.context_id, cm.member
  from cm join a using (accession) join sig using (accession, context_id) join stg_filed_context ctx using (accession, context_id)
  where cm.axis in ('InvestmentTypeAxis', 'FinancialInstrumentAxis', 'FairValueByAssetClassAxis')
),
f as (select accession, context_id, count(*) facts, count(*) filter (where concept = 'us-gaap:InvestmentOwnedAtFairValue') fv_facts from stg_filed_fact group by all)
select c.cik, c.axis, c.axes as all_axes_on_context, c.n_axes, c.period_type, count(distinct c.accession) filings, count(*) contexts, count(distinct c.member) members,
       sum(f.facts) facts, count(*) filter (where f.fv_facts > 0) contexts_with_investment_owned_at_fair_value
from c left join f using (accession, context_id)
group by all order by c.cik, c.axis, c.n_axes, contexts desc
