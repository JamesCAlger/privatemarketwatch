select cik, category, family, category_source, count(distinct accession||context_id) n from int_text_class_constraint where constraint_name='K1' group by all order by 1,2,4
