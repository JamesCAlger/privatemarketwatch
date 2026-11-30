-- C12 final counts, table 3: held rows (int_text_class_held) and findings (int_text_class_finding) per constraint and fund. Read side.
select 'held' as part, constraint_name, cik, count(*) as n from int_text_class_held group by all
union all
select 'finding', constraint_name, cik, count(*) from int_text_class_finding group by all
union all
select 'finding_positions', constraint_name, cik, sum(positions) from int_text_class_finding group by all
order by 1, 2, 3
