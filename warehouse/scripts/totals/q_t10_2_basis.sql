-- T10: the basis per fund and date, with this layer's and production's cash sums. Read-only.
select cik, report_date, basis, filed_total_excludes_cash as prod_ex_cash, filed_total, published_row_sum, published_row_difference
    , cash_fair_value as prod_cash, difference_to_filed_on_basis as prod_diff
from fact_fund_period where report_date >= '2025-09-30' order by 1, 2
