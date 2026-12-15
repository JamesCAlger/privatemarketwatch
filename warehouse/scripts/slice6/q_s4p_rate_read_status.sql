-- Slice 6 S4p: the accepted printed-rate read (int_text_rate_read) on published positions: per fund and read field, how many
-- positions have each status where the status compares the page with a tag (read_equals_tag, differs_from_tag, printed_wins_over_tag).
-- Read-only.
with r as (select * from int_text_rate_read where is_published)
, u as (
    select cik, 'spread_cash' as field, spread_cash_status as status from r
    union all select cik, 'pik_spread', pik_spread_status from r
    union all select cik, 'all_in_rate', all_in_rate_status from r
    union all select cik, 'pik_rate', pik_rate_status from r
)
select cik, field, status, count(*) as positions
from u where status in ('read_equals_tag', 'differs_from_tag', 'printed_wins_over_tag')
group by all order by all
