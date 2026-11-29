-- L11: the page source of published values: part, source, grade
select part, source, grade, count(*) as n from int_text_name_read where is_published and level is null and part in ('issuer', 'instrument_text') group by 1, 2, 3 order by 1, 2, 3
