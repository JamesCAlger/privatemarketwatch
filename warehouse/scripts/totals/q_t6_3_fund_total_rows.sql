-- T6 diagnostic: which printed block carries the fund's filed total. For every fund and period of stg_fund_financials,
-- the blocks of schedule 1 whose printed fair value equals the filed investments total (or that total plus or minus the
-- published cash), with level, kinds, close_by and label. Read-only. Run from warehouse/.
select b.cik, b.report_date, b.row_index, b.level, coalesce(array_to_string(a.kinds, '+'), '-') as kinds, a.recognised_by
    , b.close_by, b.membership_status, coalesce(b.printed_label, '(none)')[1:50] as label, b.printed_fair_value
    , f.investments_at_fair_value as filed
    , case when b.printed_fair_value = f.investments_at_fair_value then 'equal' else 'other' end as eq
from int_block b
join int_aggregate a on a.accession = b.accession and a.context_id = b.context_id
join stg_fund_financials f on f.cik = b.cik and f.report_date = b.report_date
where b.schedule_seq = 1
  and (abs(b.printed_fair_value - f.investments_at_fair_value) <= 0.001 * f.investments_at_fair_value
       or b.close_by = 'fund_total' or b.level = 'total')
order by b.cik, b.report_date, b.row_index
