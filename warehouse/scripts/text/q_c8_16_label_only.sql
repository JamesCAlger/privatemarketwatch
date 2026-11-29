select cik, count(distinct accession||context_id) label_only_positions from int_text_class_constraint where constraint_name='K1' and category_source='label' group by 1
