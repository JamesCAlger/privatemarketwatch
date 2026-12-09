-- Slice I task I6: int_industry_corrected against the read: positions, positions with an industry correction by outcome, positions
-- whose industry after corrections differs from the read (0 by owner answer 5). Read only.
select coalesce(correction_outcome, '(none)') as correction_outcome, count(*) as positions
    , count(*) filter (where differs_from_read) as differs_from_read
    , count(*) filter (where industry_filled is distinct from industry_filled_read) as filled_differs
    , sum(correction_count) as corrections
from int_industry_corrected
group by all
order by correction_outcome
