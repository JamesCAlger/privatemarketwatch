-- Slice I task I3: industry blocks (int_industry_block) per fund by the block check's check_status and named_by, with the
-- published positions they hold (a position in several blocks counts in each). A tie is consistency with the filer's own
-- subtotal, not correctness of the heading.
select cik, check_status, coalesce(named_by, '') as named_by, count(*) as blocks, sum(positions_published) as positions_published
    , sum(positions_without_industry) as positions_without_industry
from int_industry_block
group by all
order by cik, check_status, named_by
