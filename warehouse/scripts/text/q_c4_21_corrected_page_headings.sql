-- C4: for the 60 positions read after corrections (no heading source), the heading texts above their printed row in the same schedule
-- (int_page_heading, row_index below the position's) whose key a class_text heading rule of the fund names. A measurement only.
with p as (select accession, context_id, cik, row_index, schedule_seq from int_name_corrected_page_cell)
select p.cik, r.text_printed, r.category, r.issuer_kind, count(distinct p.accession || p.context_id) positions
from p join int_page_heading h on h.accession = p.accession and h.schedule_seq = p.schedule_seq and h.row_index < p.row_index
join int_class_text_rule r on r.cik = p.cik and r.source = 'heading' and r.text_key = h.norm_text
group by all
