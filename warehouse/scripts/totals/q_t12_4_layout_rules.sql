-- Totals slice T12, final counts: layout rules per fund and layout (int_block_layout_rule, loaded from the wrapper
-- copies), and the fitted filings they name. Read-only. Run from warehouse/.
select cik, layout, count(*) as rules, count(distinct fitted_from) as fitted_from_values
from main.int_block_layout_rule
group by all
union all
select cik, '(all)', count(*), count(distinct fitted_from) from main.int_block_layout_rule group by all
union all
select '(all)', '(all)', count(*), count(distinct fitted_from) from main.int_block_layout_rule
order by 1, 2
