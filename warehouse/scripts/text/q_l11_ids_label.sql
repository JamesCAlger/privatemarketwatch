-- L11: label_split rule ids in force (int_label_read), per fund: the rule id, its first and last report date and the labels it reads
select cik, rule_id, min(report_date) as first_date, max(report_date) as last_date, count(*) as labels from int_label_read where status = 'fund' group by 1, 2 order by 1, 3
