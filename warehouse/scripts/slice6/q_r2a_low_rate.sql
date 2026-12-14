-- Slice 6: the R2a candidates whose all-in rate would be below 1 (the "0.48" rows): each position with its label,
-- PIK fact as filed, unit, the printed rate cell, fair value and principal.
with c as (
    select accession, context_id, cik, report_date, value_after
    from main.int_class_value_candidate
    where field = 'interest_rate' and try_cast(value_after as double) > 0 and try_cast(value_after as double) < 1
), cells as (select accession, context_id, string_agg(distinct cell_text, ' | ') as printed from main.int_text_rate_read_cell group by all)
, v as (
    select accession, context_id
         , any_value(value_filed) filter (where field = 'pik_rate') as pik_filed
         , any_value(value) filter (where field = 'pik_rate') as pik_value
         , any_value(action) filter (where field = 'pik_rate') as pik_action
         , any_value(value) filter (where field = 'fair_value') as fair_value
         , any_value(value) filter (where field = 'principal_amount') as principal
    from main.int_field_corrected group by all
)
select c.cik, c.report_date, c.value_after, v.pik_filed, v.pik_value, v.pik_action
     , round(v.fair_value / 1e6, 1) as fv_m, round(v.principal / 1e6, 1) as principal_m
     , left(x.identifier_label, 60) as label, cells.printed
from c join v using (accession, context_id) join main.int_context_feature x using (accession, context_id)
left join cells using (accession, context_id)
order by 1, 9, 2
