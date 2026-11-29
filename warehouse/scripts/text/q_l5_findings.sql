-- Text slice L task L5: the findings (fund, constraint, rule pair) with positions. Read-only.
select right(cik, 4) as fund, constraint_name, finding_id, positions, n_case_only as c, n_punctuation_only as p, n_label_longer as ll, n_page_longer as pl, n_different as d from int_text_name_finding order by 1, 2, 4 desc
