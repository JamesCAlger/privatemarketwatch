-- Slice I task I2 (3): int_industry_read per fund and fill source, with the empty reasons and the skipped (ambiguous) steps.
select cik, coalesce(industry_fill_source, '(empty) ' || fill_empty_reason) as fill
    , count(*) as positions
    , count(*) filter (where fill_skipped is not null) as with_skipped_step
    , string_agg(distinct fill_skipped, '; ') filter (where fill_skipped is not null) as skipped_steps
from int_industry_read
group by all order by 1, 2
