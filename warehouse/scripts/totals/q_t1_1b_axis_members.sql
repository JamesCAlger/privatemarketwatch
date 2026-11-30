-- Task T1, measurement 1b: for the ambiguous axes of q_t1_1_axes.sql, per fund and axis, the most frequent members on
-- identifier-less, period-end contexts carrying the us-gaap investment fair value (the same context set), with the
-- number of contexts and a sample label of the printed row is NOT read (role and members only). Read-only.
with ctx as (
    select s.accession, s.context_id, s.cik
    from int_role_structure s
    join int_context_feature cf on cf.accession = s.accession and cf.context_id = s.context_id
    where s.role = 'not_schedule' and s.role_rule = 1
      and cf.is_filing_period_end and cf.fair_value_source = 'standard'
)
, mem as (
    select c.cik, c.accession, c.context_id, regexp_replace(m.axis, '^.*:', '') as axis_local
        , regexp_replace(m.member, '^.*:', '') as member_local
    from ctx c
    join stg_filed_context_member m on m.accession = c.accession and m.context_id = c.context_id
)
, ranked as (
    select cik, axis_local, member_local, count(*) as contexts
        , row_number() over (partition by cik, axis_local order by count(*) desc, member_local) as rk
    from mem
    where axis_local in ('EquitySecuritiesByIndustryAxis', 'DebtInstrumentAxis', 'LongtermDebtTypeAxis'
        , 'StatementEquityComponentsAxis', 'LegalEntityAxis', 'FinancialInstrumentAxis', 'InvestmentTypeAxis'
        , 'InvestmentIssuerAffiliationAxis', 'StatementGeographicalAxis', 'DerivativeInstrumentRiskAxis')
    group by 1, 2, 3
)
select cik, axis_local, string_agg(member_local || ' (' || contexts || ')', '; ' order by rk) as top_members
from ranked where rk <= 8
group by 1, 2 order by 1, 2
