-- Slice 6 S0 item 4b: printed number against tagged number (int_text_check_number_tag verdicts, published), and the
-- leg arithmetic check (int_rate_legs_check rows: cash plus PIK not equal to all-in).
select 'number_tag' as chk, cik, verdict as k, count(*) as n from main.int_text_check_number_tag where is_published group by all
union all
select 'legs_check', l.cik, case when abs(l.difference) <= 0.01 then 'within 0.01' else 'differs' end, count(*)
from main.int_rate_legs_check l join main.int_row_corrected r using (accession, context_id) where r.is_published group by all
order by 1, 2, 4 desc
