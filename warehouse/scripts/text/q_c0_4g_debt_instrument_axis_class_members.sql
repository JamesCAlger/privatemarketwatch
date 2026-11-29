-- C0 section 4: contexts that carry DebtInstrumentAxis with a first-lien or second-lien secured-debt member and an InvestmentOwnedAtFairValue fact, per fund: the full set of axes on those contexts, period type, contexts and filings. Tests whether this axis (a borrowings axis in general) holds a class on investments.
with a as (select distinct cik, accession from int_text_name_read),
cm as (select accession, context_id, regexp_extract(axis, '[^:]+$') axis, regexp_extract(member, '[^:]+$') member from stg_filed_context_member),
sig as (select accession, context_id, string_agg(axis, ' + ' order by axis) axes from cm group by all),
t as (select distinct accession, context_id, member from cm where axis = 'DebtInstrumentAxis' and regexp_matches(member, 'Lien|SecuredDebt')),
fvc as (select accession, context_id, max(value_numeric) v from stg_filed_fact where concept = 'us-gaap:InvestmentOwnedAtFairValue' group by all)
select a.cik, sig.axes, ctx.period_type, count(*) contexts, count(distinct t.accession) filings, count(distinct t.member) members, min(t.member) as first_member, max(t.member) as last_member
from t join a using (accession) join sig using (accession, context_id) join stg_filed_context ctx using (accession, context_id) join fvc using (accession, context_id)
group by all order by 1, 4 desc
