-- T10: snapshot of fact_fund_period's basis and differences before the macro binding fix (run once, kept for the
-- comparison in q_t10_6). Read-only: prints the rows.
select cik, report_date, filed_total_excludes_cash, difference_to_filed_on_basis, basis, published_row_difference
from fact_fund_period order by 1, 2
