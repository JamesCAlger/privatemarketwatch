-- Slice 6 S4a build: published positions whose spread is unresolved (text_not_read) with no spread tag and a corrected PIK rate above
-- zero: the interest_rate row's status, reason and whether a rate tag was filed; the printed-rate read's reference rate status;
-- whether the fund declares the coupon or the margin reading on the date; by fund. Read-only.
with pub as (select accession, context_id from int_row_corrected where is_published)
, f as (
    select f.accession, f.context_id, any_value(f.cik) as cik, any_value(f.report_date) as report_date
         , any_value(status) filter (where field = 'spread') as s_status
         , any_value(reason) filter (where field = 'spread') as s_reason
         , any_value(value_filed) filter (where field = 'spread') as s_filed
         , any_value(value) filter (where field = 'pik_rate') as p
         , any_value(status) filter (where field = 'interest_rate') as ir_status
         , any_value(reason) filter (where field = 'interest_rate') as ir_reason
         , any_value(value_filed) filter (where field = 'interest_rate') as ir_filed
         , any_value(value_filed) filter (where field = 'interest_rate_cash') as cash_filed
    from int_field_corrected f semi join pub using (accession, context_id)
    where field in ('spread', 'pik_rate', 'interest_rate', 'interest_rate_cash') group by 1, 2
)
, rr as (select cik, action, valid_from, valid_to from stg_reading_rule where action in ('pik_only_is_coupon', 'pik_only_is_margin'))
select f.cik, f.ir_status, f.ir_reason, f.ir_filed is not null as ir_filed, f.cash_filed is not null as cash_filed
     , t.reference_rate_status
     , exists (select 1 from rr where rr.cik = f.cik and rr.action = 'pik_only_is_coupon' and (rr.valid_from is null or rr.valid_from <= f.report_date) and (rr.valid_to is null or rr.valid_to >= f.report_date)) as coupon
     , exists (select 1 from rr where rr.cik = f.cik and rr.action = 'pik_only_is_margin' and (rr.valid_from is null or rr.valid_from <= f.report_date) and (rr.valid_to is null or rr.valid_to >= f.report_date)) as margin
     , count(*) as n
from f left join int_text_rate_read t using (accession, context_id)
where f.s_status = 'unresolved' and f.s_reason = 'text_not_read' and f.s_filed is null and f.p > 0
group by all order by all
