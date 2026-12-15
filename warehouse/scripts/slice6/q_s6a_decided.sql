-- Slice 6 S6a (2026-12-14): the rows of int_rate_page_over_tag per fund, case, decision and reason (the pin of var
-- rate_page_over_tag_pin is the decided rows per fund and reason), then every row with its tag, page number and the published values.
-- Read-only.
select 'count' as part, cik, case_kind, decision, reason, count(*) as positions
     , null::date as report_date, null::varchar as context_id, null::double as tag_value, null::double as page_value
     , null::double as pik_rate, null::double as interest_rate, null::double as interest_rate_cash, null::varchar as reading_rule_id
from int_rate_page_over_tag group by all
union all
select 'row', cik, case_kind, decision, reason, null, report_date, context_id, round(tag_value, 4), page_value, pik_rate
     , round(interest_rate, 4), round(interest_rate_cash, 4), reading_rule_id
from int_rate_page_over_tag
order by 1, 2, 3, 4, 5, 8
