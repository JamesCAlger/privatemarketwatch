-- C4: findings per constraint and fund
select constraint_name, cik, count(*) findings, sum(positions) positions from int_text_class_finding group by all order by 1, 2
