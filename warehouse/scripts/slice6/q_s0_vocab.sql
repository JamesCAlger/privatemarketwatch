-- Slice 6 S0: vocabulary of the class fields and of the text rate read's statuses (published positions).
select 'class:' || field as what, value, count(*) as n from main.int_class_corrected group by all
union all select 'text.all_in_rate_status', all_in_rate_status, count(*) from main.int_text_rate_read where is_published group by all
union all select 'text.spread_status', spread_status, count(*) from main.int_text_rate_read where is_published group by all
union all select 'text.reference_rate_status', reference_rate_status, count(*) from main.int_text_rate_read where is_published group by all
union all select 'text.pik_rate_status', pik_rate_status, count(*) from main.int_text_rate_read where is_published group by all
union all select 'text.cash_rate_status', cash_rate_status, count(*) from main.int_text_rate_read where is_published group by all
union all select 'text.rate_type', rate_type, count(*) from main.int_text_rate_read where is_published group by all
union all select 'text.all_in_source', all_in_source, count(*) from main.int_text_rate_read where is_published group by all
order by 1, 3 desc
