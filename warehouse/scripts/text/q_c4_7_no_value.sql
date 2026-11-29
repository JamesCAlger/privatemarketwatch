-- C4: published positions with no category (read side and position model), per fund
select 'read' basis, cik, count(*) n from int_text_class_read where field = 'category' and status = 'no_value' group by all
union all
select 'position', cik, count(*) from int_text_class_position where category is null group by all
order by 1, 2
