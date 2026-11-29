-- L11 part B: int_name_corrected before (snapshot of 3d92917f) against after, on the columns both have. Rows that differ, by fund, field,
-- old status/reason -> new status/reason.
with b as (select * from read_parquet('../scratch/2026-11-29_l11b/int_name_corrected_before.parquet'))
, a as (select * from int_name_corrected)
, bx as (select * from b except all select accession, context_id, field, cik, report_date, is_published, has_page_row, value_read, source_read, rule_id_read, grade_read, bracket_moved, value, status, reason, label_unparsed_reason, correction_id, correction_store, correction_note, page_value, differs_from_page from a)
select right(bx.cik, 4) as cik, bx.field, bx.status as old_status, bx.reason as old_reason, a.status as new_status, a.reason as new_reason
    , count(*) as n, count(*) filter (where a.value is distinct from bx.value) as value_changed
    , count(*) filter (where a.differs_from_page) as differs_true
from bx
left join a on a.accession = bx.accession and a.context_id = bx.context_id and a.field = bx.field
group by all order by 1, 2, 3
