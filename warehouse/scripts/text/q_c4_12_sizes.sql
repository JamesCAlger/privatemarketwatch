-- C4: sizes of the read inputs and outputs
select 'int_position_heading' t, count(*) n from int_position_heading union all
select 'int_label_part instrument', count(*) from int_label_part where part = 'instrument_text' union all
select 'int_text_class_source', count(*) from int_text_class_source union all
select 'int_text_class_read', count(*) from int_text_class_read union all
select 'int_text_class_held', count(*) from int_text_class_held union all
select 'int_text_class_finding', count(*) from int_text_class_finding union all
select 'int_class_corrected_page', count(*) from int_class_corrected_page union all
select 'int_text_class_position', count(*) from int_text_class_position
