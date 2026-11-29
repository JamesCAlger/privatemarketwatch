-- L11: rows per name model (compare baseline and current build)
select 'int_label_part' as k, count(*) as n from int_label_part union all select 'int_label_part issuer', count(*) from int_label_part where part = 'issuer'
union all select 'int_label_part instrument_text', count(*) from int_label_part where part = 'instrument_text'
union all select 'int_label_part rate_text', count(*) from int_label_part where part = 'rate_text'
union all select 'int_label_part maturity_text', count(*) from int_label_part where part = 'maturity_text'
union all select 'int_page_name_cell', count(*) from int_page_name_cell union all select 'int_page_name_cell cut', count(*) from int_page_name_cell where instrument_cut = 'cut'
union all select 'int_page_name_cell refused', count(*) from int_page_name_cell where instrument_cut = 'refused'
union all select 'int_label_outcome unparsed', count(*) from int_label_outcome where outcome = 'unparsed'
union all select 'int_label_outcome unparsed published', count(*) from int_label_outcome where outcome = 'unparsed' and is_published
union all select 'int_text_name_read', count(*) from int_text_name_read union all select 'int_text_name_held', count(*) from int_text_name_held
union all select 'int_text_name_withheld', count(*) from int_text_name_withheld union all select 'int_text_name_finding', count(*) from int_text_name_finding
union all select 'int_text_name_constraint', count(*) from int_text_name_constraint union all select 'int_text_name_worklist', count(*) from int_text_name_worklist
union all select 'int_name_corrected', count(*) from int_name_corrected union all select 'cmp_name', count(*) from cmp_name
union all select 'int_name_corrected_finding', count(*) from int_name_corrected_finding
order by 1
