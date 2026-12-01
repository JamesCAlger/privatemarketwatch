-- T11: production-only misses per fund and computed cause, the numbers var cmp_block_production_only_miss_max holds.
-- Also every comparison per fund. Read-only.
select cik, comparison, coalesce(production_miss_cause, '-') as production_miss_cause, count(*) as blocks
    , round(sum(abs(production_difference)) / 1e6, 3) as abs_production_difference_musd
    , round(sum(abs(our_difference)) / 1e6, 3) as abs_our_difference_musd
from cmp_block group by all order by all
