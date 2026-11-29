select f.cik, f.constraint_name, count(*) as findings, sum(f.positions) as positions from int_text_name_finding f group by 1, 2 order by 2, 1
