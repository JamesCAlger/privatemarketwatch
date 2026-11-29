-- C0 section 4 (fix round 1: the reading table AND the exceptions were built with the sums in view for every fund, so a match shows only that the tagged members cover the total; it tests no position's class): do the tagged class members sum to the fund's total investments at fair value? Per fund and quarter (every filing), on the one axis chosen per fund, sum the members the reader marked as class components (reading table below: the reader's judgment from the member names and the sums, not a rule) at the report date (single-axis instant contexts, us-gaap:InvestmentOwnedAtFairValue, largest fact per context) and compare with (a) the warehouse's published fair value excluding cash positions (int_field_corrected over int_row_corrected, published and not cash), (b) the filed total (fact_fund_period.investments_at_fair_value_filed, where the filing has a row), (c) a tagged total member where the fund tags one. A quarter is 'matches' when the absolute difference to the warehouse is at most 1,000,000 (the reading unit of the filings, a ceiling for rounding, not a tolerance for errors). This is a check of totals, not of rows.
with reading(cik, axis, member, role) as (values
  ('0001287750','InvestmentTypeAxis','DebtSecuritiesFirstLienSeniorSecuredLoansMember','class'),
  ('0001287750','InvestmentTypeAxis','DebtSecuritiesSecondLienSeniorSecuredLoansMember','class'),
  ('0001287750','InvestmentTypeAxis','SeniorSubordinatedLoansMember','class'),
  ('0001287750','InvestmentTypeAxis','PreferredStockMember','class'),
  ('0001287750','InvestmentTypeAxis','OtherAggregatedInvestmentsMember','class'),
  ('0001287750','InvestmentTypeAxis','SubordinatedCertificatesOfTheSDLPMember','class'),
  ('0001287750','InvestmentTypeAxis','IvyHillAssetManagementLPMember','class'),
  ('0001287750','InvestmentTypeAxis','DebtSecuritiesFirstLienSeniorSecuredLoansUnitrancheMember','subset'),
  ('0001287750','InvestmentTypeAxis','IvyHillAssetManagementLPEquityInvestmentMember','subset'),
  ('0001287750','InvestmentTypeAxis','IvyHillAssetManagementLPDebtInvestmentMember','subset'),
  ('0001803498','InvestmentTypeAxis','DebtSecuritiesFirstLienMember','class'),
  ('0001803498','InvestmentTypeAxis','DebtSecuritiesSecondLienMember','class'),
  ('0001803498','InvestmentTypeAxis','UnsecuredDebtMember','class'),
  ('0001803498','InvestmentTypeAxis','DebtSecuritiesUnsecuredDebtMember','class'),
  ('0001803498','InvestmentTypeAxis','EquitySecuritiesMember','class'),
  ('0001803498','InvestmentTypeAxis','StructuredFinanceMember','class'),
  ('0001803498','InvestmentTypeAxis','JointVentureMember','class'),
  ('0001803498','InvestmentTypeAxis','EquitySecuritiesAndOtherMember','duplicate'),
  ('0001803498','InvestmentTypeAxis','StructuredFinanceDebtInstrumentsMember','subset'),
  ('0001803498','InvestmentTypeAxis','StructuredFinanceEquityInstrumentsMember','subset'),
  ('0001803498','InvestmentTypeAxis','InvestmentPortfolioMember','total'),
  ('0001803498','InvestmentTypeAxis','RestrictedSecuritiesMember','duplicate'),
  ('0001803498','InvestmentTypeAxis','CashAndCashEquivalentsMember','cash'),
  ('0001803498','InvestmentTypeAxis','TotalPortfolioInvestmentsCashAndCashEquivalentsMember','total_with_cash'),
  ('0001812554','FinancialInstrumentAxis','DebtSecuritiesFirstLienMember','class'),
  ('0001812554','FinancialInstrumentAxis','DebtSecuritiesSecondLienMember','class'),
  ('0001812554','FinancialInstrumentAxis','UnsecuredDebtMember','class'),
  ('0001812554','FinancialInstrumentAxis','CommonStockMember','class'),
  ('0001812554','FinancialInstrumentAxis','PreferredStockMember','class'),
  ('0001812554','FinancialInstrumentAxis','JointVenturesMember','class'),
  ('0001812554','FinancialInstrumentAxis','SpecialtyFinanceDebtInvestmentsMember','class'),
  ('0001812554','FinancialInstrumentAxis','SpecialtyFinanceEquityInvestmentsMember','class'),
  ('0001837532','InvestmentTypeAxis','FirstLienSecuredDebtMember','class'),
  ('0001837532','InvestmentTypeAxis','SecondLienSecuredDebtMember','class'),
  ('0001837532','InvestmentTypeAxis','UnsecuredDebtMember','class'),
  ('0001837532','InvestmentTypeAxis','PreferredStockMember','class'),
  ('0001837532','InvestmentTypeAxis','CommonStockMember','class'),
  ('0001837532','InvestmentTypeAxis','CommonEquityInterestsMember','class'),
  ('0001838126','InvestmentTypeAxis','DebtSecuritiesFirstLienMember','class'),
  ('0001838126','InvestmentTypeAxis','DebtSecuritiesSecondLienMember','class'),
  ('0001838126','InvestmentTypeAxis','UnsecuredDebtMember','class'),
  ('0001838126','InvestmentTypeAxis','OtherSecuredDebtMember','class'),
  ('0001838126','InvestmentTypeAxis','SecuredDebtOtherMember','class'),
  ('0001838126','InvestmentTypeAxis','EquitySecuritiesMember','class'),
  ('0001838126','InvestmentTypeAxis','StructuredFinanceMember','class'),
  ('0001838126','InvestmentTypeAxis','StructuredFinanceInvestmentsSectorMember','class'),
  ('0001838126','InvestmentTypeAxis','InvestmentsInJointVenturesMember','class'),
  ('0001838126','InvestmentTypeAxis','TotalInvestmentsMember','total'),
  ('0001838126','InvestmentTypeAxis','CashMember','cash'),
  ('0001838126','InvestmentTypeAxis','TotalCashMember','duplicate'),
  ('0001838126','InvestmentTypeAxis','TotalInvestmentPortfolioAndCashMember','total_with_cash'),
  ('0001812554','FinancialInstrumentAxis','InvestmentFundsAndVehiclesMember','class')
),
-- Exceptions: a member read as class by default but excluded in a quarter range because another member of the same axis carries the amount in that range (member-keyed, per fund and quarter range; not keyed on equal value: the two HPS members hold different amounts). kept_member is the member that stays counted. Found by reading the differing quarters of this query: the exceptions were built with the sums in view.
ex(cik, axis, member, kept_member, from_q, to_q, role) as (values
  ('0001803498','InvestmentTypeAxis','DebtSecuritiesUnsecuredDebtMember','UnsecuredDebtMember','2022-09-30','2022-12-31','excluded'),
  ('0001803498','InvestmentTypeAxis','DebtSecuritiesUnsecuredDebtMember','UnsecuredDebtMember','2023-12-31','2023-12-31','excluded'),
  ('0001803498','InvestmentTypeAxis','DebtSecuritiesUnsecuredDebtMember','UnsecuredDebtMember','2024-12-31','2024-12-31','excluded'),
  ('0001838126','InvestmentTypeAxis','OtherSecuredDebtMember','SecuredDebtOtherMember','2025-06-30','2025-09-30','excluded'),
  ('0001837532','InvestmentTypeAxis','CommonEquityInterestsMember','CommonStockMember','2025-03-31','2025-03-31','excluded')
),
a as (select cik, accession, max(report_date) rd from int_text_name_read group by all),
cm as (select accession, context_id, regexp_extract(axis, '[^:]+$') axis, regexp_extract(member, '[^:]+$') member from stg_filed_context_member),
one as (select accession, context_id, any_value(axis) axis, any_value(member) member from cm group by accession, context_id having count(*) = 1),
v as (
  select a.cik, a.rd, one.axis, one.member, max(f.value_numeric) val
  from a join one using (accession) join stg_filed_context ctx using (accession, context_id) join stg_filed_fact f using (accession, context_id)
  where ctx.period_type = 'instant' and ctx.instant_date = a.rd and f.concept = 'us-gaap:InvestmentOwnedAtFairValue'
  group by a.cik, a.rd, one.axis, one.member, ctx.context_id
),
rv as (
  select v.cik, v.rd, v.axis, v.member, v.val, coalesce(ex.role, reading.role) as role
  from v left join reading using (cik, axis, member)
  left join ex on ex.cik = v.cik and ex.axis = v.axis and ex.member = v.member and v.rd between cast(ex.from_q as date) and cast(ex.to_q as date)
),
r as (
  select v.cik, v.rd, v.axis, count(*) filter (where v.role = 'class') class_members,
         sum(v.val) filter (where v.role = 'class') class_sum,
         max(v.val) filter (where v.role = 'total') tagged_total,
         count(*) filter (where v.role is null) unread_members_with_value,
         string_agg(v.member, ', ') filter (where v.role is null) unread_list,
         count(*) filter (where v.role = 'excluded') excluded_members
  from rv v
  where v.axis in (select r2.axis from reading r2 where r2.cik = v.cik)
  group by v.cik, v.rd, v.axis
),
w as (
  select p.cik, p.report_date rd, sum(fv.value) wh_fv
  from int_row_corrected p join int_field_corrected fv on fv.accession = p.accession and fv.context_id = p.context_id and fv.field = 'fair_value'
  where p.is_published and not p.is_cash group by all
)
select r.cik, r.rd as report_date, r.axis, r.class_members, r.class_sum, w.wh_fv as warehouse_fv_ex_cash, r.class_sum - w.wh_fv as diff_to_warehouse,
       ff.investments_at_fair_value_filed as filed_total, r.class_sum - ff.investments_at_fair_value_filed as diff_to_filed,
       r.tagged_total, r.class_sum - r.tagged_total as diff_to_tagged_total,
       case when abs(r.class_sum - w.wh_fv) <= 1000000 then 'matches' else 'differs' end as vs_warehouse,
       r.excluded_members, r.unread_members_with_value, r.unread_list
from r left join w on w.cik = r.cik and w.rd = r.rd
left join fact_fund_period ff on ff.cik = r.cik and ff.report_date = r.rd
order by r.cik, r.rd desc
