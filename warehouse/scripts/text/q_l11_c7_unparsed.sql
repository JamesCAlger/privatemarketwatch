select cik, unparsed_reason, count(*) as labels from int_label_outcome where outcome = 'unparsed' and is_published group by 1, 2 order by 1, 2
