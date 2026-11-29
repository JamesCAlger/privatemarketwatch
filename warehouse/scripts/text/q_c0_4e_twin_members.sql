-- C0 section 4 (fix round 1): class-axis members that carry the same amount as another member of the same axis, in two listings. kind 'equal_value': members of one axis with exactly the same non-zero value in a quarter (BCRED, Apollo, Ares sub-members and others). kind 'member_keyed_exception': the exceptions used by q_c0_4c (an excluded member and the member kept, per fund and quarter range) with both values and whether they are equal: the two HPS members of 2025-06-30 and 2025-09-30 are NOT equal (OtherSecuredDebtMember is lower by 9.468M than SecuredDebtOtherMember; SecuredDebtOtherMember equals the amount of OtherSecuredDebtMember on the other axis, and dropping OtherSecuredDebtMember makes the sum equal the tagged total). So a twin rule for task C6 must be keyed on member, fund and quarter range, never on equal value. The exceptions list was built with the sums in view.
with a as (select cik, accession, max(report_date) rd from int_text_name_read group by all),
cm as (select accession, context_id, regexp_extract(axis, '[^:]+$') axis, regexp_extract(member, '[^:]+$') member from stg_filed_context_member),
one as (select accession, context_id, any_value(axis) axis, any_value(member) member from cm group by accession, context_id having count(*) = 1),
v as (
  select a.cik, a.rd, one.axis, one.member, max(f.value_numeric) val
  from a join one using (accession) join stg_filed_context ctx using (accession, context_id) join stg_filed_fact f using (accession, context_id)
  where ctx.period_type = 'instant' and ctx.instant_date = a.rd and f.concept = 'us-gaap:InvestmentOwnedAtFairValue' and one.axis in ('InvestmentTypeAxis', 'FinancialInstrumentAxis')
  group by a.cik, a.rd, one.axis, one.member, ctx.context_id
),
ex(cik, axis, member, kept_member, from_q, to_q) as (values
  ('0001803498','InvestmentTypeAxis','DebtSecuritiesUnsecuredDebtMember','UnsecuredDebtMember','2022-09-30','2022-12-31'),
  ('0001803498','InvestmentTypeAxis','DebtSecuritiesUnsecuredDebtMember','UnsecuredDebtMember','2023-12-31','2023-12-31'),
  ('0001803498','InvestmentTypeAxis','DebtSecuritiesUnsecuredDebtMember','UnsecuredDebtMember','2024-12-31','2024-12-31'),
  ('0001838126','InvestmentTypeAxis','OtherSecuredDebtMember','SecuredDebtOtherMember','2025-06-30','2025-09-30'),
  ('0001837532','InvestmentTypeAxis','CommonEquityInterestsMember','CommonStockMember','2025-03-31','2025-03-31')
)
select 'equal_value' as kind, cik, rd as report_date, axis, string_agg(member, ' = ' order by member) as members, val as value_excluded_or_first, val as value_kept
from v where val <> 0 group by cik, rd, axis, val having count(distinct member) > 1
union all
select 'member_keyed_exception', ex.cik, x.rd, ex.axis, ex.member || ' dropped, ' || ex.kept_member || ' kept' || case when x.val = k.val then ' (equal)' else ' (NOT equal)' end, x.val, k.val
from ex join v x on x.cik = ex.cik and x.axis = ex.axis and x.member = ex.member and x.rd between cast(ex.from_q as date) and cast(ex.to_q as date)
left join v k on k.cik = ex.cik and k.axis = ex.axis and k.member = ex.kept_member and k.rd = x.rd
order by 1, 2, 3, 4
