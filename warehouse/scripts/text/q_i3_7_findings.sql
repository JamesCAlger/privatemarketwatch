-- Slice I task I3: industry findings (int_industry_finding) per fund and constraint, with their held rows and positions, and
-- one example each. A finding is a disagreement between texts and tags the same filer wrote; it does not say which is right.
select cik, constraint_name, held_rule_key, positions, held_rows, first_report_date, last_report_date, example
from int_industry_finding
order by cik, constraint_name, held_rule_key
