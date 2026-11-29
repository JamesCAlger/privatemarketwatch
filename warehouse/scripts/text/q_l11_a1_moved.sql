-- L11 A1: rows flagged bracket_moved in the page cell, the read and the corrected basis; label parts with a moved bracket; and the old/new refusal counts the old_new test ceilings name
select 'page cell' as k, count(*) as n from int_page_name_cell where bracket_moved
union all select 'read issuer', count(*) from int_text_name_read where bracket_moved and part = 'issuer'
union all select 'read instrument_text', count(*) from int_text_name_read where bracket_moved and part = 'instrument_text'
union all select 'corrected issuer', count(*) from int_name_corrected where bracket_moved and field = 'issuer'
union all select 'corrected instrument_text', count(*) from int_name_corrected where bracket_moved and field = 'instrument_text'
union all select 'label part issuer moved', count(*) from int_label_part where moved_bracket is not null and part = 'issuer'
union all select 'label part issuer moved, published', count(*) from int_label_part p where moved_bracket is not null and part = 'issuer' and exists (select 1 from int_page_name_cell c where c.accession = p.accession and c.context_id = p.context_id)
union all select 'N1 fail', count(*) from int_text_name_constraint where constraint_name = 'N1_label_rebuild' and result = 'fail'
order by 1
