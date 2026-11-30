-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_6a_sum_check.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: 6, fund-level sum check at 2026-03-31 and later
-- Rule set: none
-- Read-only: select only, no write.
-- q_t_6a: the warehouse's fund-level sum check (macro sum_not_tied_rows, corrected=true) re-written by hand for 2026-03-31,
-- 2026-06-30 and 2026-09-30, every row shown (tied or not). Basis: published positions after corrections
-- (int_row_corrected is_published), corrected fair value (status normalised or corrected), against stg_fund_financials
-- investments_at_fair_value; ex cash where the fund declares filed_total_excludes_cash (stg_reading_rule) or the A04
-- evidence holds. Tolerance var reconcile_tolerance = 500000 (dbt_project.yml).
with published as (
  select s.cik, s.report_date, sum(n.value) published_fair_value,
    coalesce(sum(n.value) filter (where s.is_cash), 0) cash_fair_value,
    count(*) filter (where n.status not in ('normalised', 'corrected')) fv_not_normalised, count(*) n_pos
  from int_row_corrected s join int_field_corrected n on n.accession = s.accession and n.context_id = s.context_id and n.field = 'fair_value'
  where s.is_published and s.report_date >= date '2026-03-31'
  group by 1, 2
), c as (
  select p.*, f.investments_at_fair_value filed_total, f.cash_equivalents_at_fair_value cash_filed,
    p.published_fair_value - f.investments_at_fair_value difference,
    p.published_fair_value - p.cash_fair_value - f.investments_at_fair_value difference_ex_cash,
    exists (select 1 from stg_reading_rule r where r.action = 'filed_total_excludes_cash' and r.cik = p.cik
      and (r.valid_from is null or p.report_date >= r.valid_from) and (r.valid_to is null or p.report_date <= r.valid_to)) declared
  from published p left join stg_fund_financials f on f.cik = p.cik and f.report_date = p.report_date
)
select cik, report_date, n_pos, round(filed_total / 1e6, 3) filed_m, round(published_fair_value / 1e6, 3) published_m, round(cash_fair_value / 1e6, 3) cash_m,
  declared, round(difference, 0) diff, round(difference_ex_cash, 0) diff_ex_cash,
  declared or coalesce(cash_fair_value <> 0 and abs(difference) > 500000 and abs(difference_ex_cash) <= 500000 and cash_filed > 0
    and abs(cash_fair_value - cash_filed) <= 0.005 * filed_total, false) as ex_cash_basis,
  fv_not_normalised
from c order by cik, report_date
