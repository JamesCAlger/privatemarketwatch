-- C4: the position populations per fund (read side and after corrections)
with sr as (select cik, count(*) n from int_source_row where is_published group by 1)
, rc as (select cik, count(*) n from int_row_corrected where is_published group by 1)
, pp as (select cik, count(*) n, count(*) filter (where placement_status='one_row') n_one_row from int_page_position where is_published group by 1)
, nr as (select cik, count(distinct accession||'|'||context_id) n from int_text_name_read where is_published group by 1)
, nri as (select cik, count(*) filter (where source='page') n_page, count(*) filter (where source='label') n_label from int_text_name_read where is_published and part='instrument_text' group by 1)
, cp as (select cik, count(*) n, count(*) filter (where instrument_text is not null) n_instr from int_name_corrected_page_cell group by 1)
, cash as (select cik, count(*) n from int_source_row where is_published and is_cash group by 1)
select sr.cik, sr.n source_row_pub, rc.n row_corrected_pub, pp.n page_position_pub, pp.n_one_row, nr.n name_read_pub, nri.n_page instr_page, nri.n_label instr_label, cp.n corrected_page, cp.n_instr, cash.n cash_pub
from sr left join rc using (cik) left join pp using (cik) left join nr using (cik) left join nri using (cik) left join cp using (cik) left join cash using (cik)
order by 1
