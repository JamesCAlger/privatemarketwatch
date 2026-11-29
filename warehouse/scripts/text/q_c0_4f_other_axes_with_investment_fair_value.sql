-- C0 section 4: which other axes carry a us-gaap:InvestmentOwnedAtFairValue fact (investments at fair value) on a context, besides the identifier and the three class axes, per fund: contexts, distinct members, and a sample member. Axes that carry a class or lien in their member names would show here. LongtermDebtTypeAxis (the fund's own borrowings) is not an investments axis and is left out.
with a as (select distinct cik, accession from int_text_name_read),
cm as (select accession, context_id, regexp_extract(axis, '[^:]+$') axis, regexp_extract(member, '[^:]+$') member from stg_filed_context_member),
fvc as (select distinct accession, context_id from stg_filed_fact where concept = 'us-gaap:InvestmentOwnedAtFairValue')
select a.cik, cm.axis, count(distinct (cm.accession, cm.context_id)) contexts, count(distinct cm.member) members, min(cm.member) as first_member_alphabetical, max(cm.member) as last_member_alphabetical
from cm join a using (accession) join fvc using (accession, context_id)
where cm.axis not in ('InvestmentIdentifierAxis', 'InvestmentTypeAxis', 'FinancialInstrumentAxis', 'FairValueByAssetClassAxis', 'LongtermDebtTypeAxis')
group by a.cik, cm.axis order by a.cik, contexts desc
