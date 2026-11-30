-- Task T1, measurement 2: contexts per fund, role and rule of int_source_row, every filing (selected or not).
-- Run before the change (target/warehouse.duckdb at afb2e83c) and after the full build. Read-only.
select cik, role, role_rule, count(*) as contexts
from int_source_row
group by all
order by cik, role_rule, role
