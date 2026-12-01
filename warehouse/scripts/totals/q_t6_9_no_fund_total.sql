-- T6: fund-quarters with a filed total and no printed block equal to it (q_t6_7_fund_agreement.sql, 'no fund-total
-- block'): the blocks of schedule 1 closed as fund_total or of level total, and the printed total rows of the filing whose
-- printed value equals the filed total (any status), with how far the largest block is from the filed total. Read-only.
-- Run from warehouse/.
with fin as (select cik, report_date, investments_at_fair_value as filed_total from stg_fund_financials)
, missing as (
    select f.* from fin f
    where exists (select 1 from int_block_check c where c.cik = f.cik and c.report_date = f.report_date)
      and not exists (select 1 from int_block_check c where c.cik = f.cik and c.report_date = f.report_date
                      and c.schedule_seq = 1 and c.filed_value = f.filed_total)
)
select 'block' as part, m.cik, m.report_date, c.row_index, coalesce(c.printed_label, '-')[1:40] as label, c.level
    , c.close_by_level, c.status, c.filed_value, m.filed_total, c.filed_value - m.filed_total as gap
from missing m
join (select *, membership_source as close_by_level from int_block_check) c on c.cik = m.cik and c.report_date = m.report_date
where c.schedule_seq = 1
qualify row_number() over (partition by m.cik, m.report_date order by c.filed_value desc) <= 2
union all
select 'total_row', m.cik, m.report_date, t.row_index, coalesce(t.printed_label, '-')[1:40], t.level, t.role, t.status
    , t.printed_fair_value, m.filed_total, t.printed_fair_value - m.filed_total
from missing m
join int_page_total_row t on t.cik = m.cik and t.report_date = m.report_date and t.printed_fair_value = m.filed_total
order by 2, 3, 1, 4
