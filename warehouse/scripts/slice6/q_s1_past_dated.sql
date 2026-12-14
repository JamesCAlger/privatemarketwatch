-- Slice 6: published positions whose maturity (page or tag) is before the report date: by fund and how far past,
-- with the largest examples.
with m as (
    select f.accession, f.context_id, f.cik, f.report_date, f.value_date, f.action
         , date_diff('day', f.value_date, f.report_date) as days_past
    from main.int_field_corrected f join main.int_row_corrected r using (accession, context_id)
    where f.field = 'maturity_date' and f.value_date < f.report_date and r.is_published
), v as (
    select accession, context_id
         , any_value(value) filter (where field = 'fair_value') as fv
         , any_value(value) filter (where field = 'principal_amount') as principal
    from main.int_field_corrected group by all
), t as (select accession, context_id, cell_text from main.int_text_maturity_read)
select m.cik, m.report_date, m.value_date, m.days_past, m.action, t.cell_text
     , round(v.fv / 1e6, 2) as fv_m, round(v.principal / 1e6, 2) as principal_m
     , left(x.identifier_label, 70) as label
from m join v using (accession, context_id) join main.int_context_feature x using (accession, context_id)
left join t using (accession, context_id)
order by m.cik, label, m.report_date
