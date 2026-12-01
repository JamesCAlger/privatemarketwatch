-- T11: cmp_block per fund: determined blocks by comparison, with sums of the differences. Read-only.
select cik, comparison, count(*) as blocks
    , sum(members_no_production_row) as members_no_prod_row
    , sum(members_value_differs) as members_value_differs
    , round(sum(abs(production_difference)) / 1e6, 3) as abs_prod_diff_musd
    , round(sum(abs(our_difference)) / 1e6, 3) as abs_our_diff_musd
from cmp_block group by all order by all
