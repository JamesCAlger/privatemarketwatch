-- Slice 6 S1: corrections on maturity_date and maturity_precision (int_correction_application, target rows), with the
-- page cell of the target position where it has one (int_text_cell, header 'maturitydate').
with pos as (
    select accession, context_id, row_index, table_index, is_published
    from main.int_page_position where placement_status = 'one_row'
)
select a.cik, a.field_row, a.value_column, a.step, a.outcome, a.reason, a.store
     , a.accession, a.context_id, p.is_published
     , a.value_before, a.value_after, t.text as page_text
from main.int_correction_application a
left join pos p on p.accession = a.accession and p.context_id = a.context_id
left join main.int_text_cell t on t.accession = a.accession and t.row_index = p.row_index and t.table_index = p.table_index
                              and t.header_signature = 'maturitydate'
where a.field_row in ('maturity_date', 'maturity_precision') or a.field in ('maturity_date', 'maturity_precision')
order by a.field_row, a.cik, a.accession
