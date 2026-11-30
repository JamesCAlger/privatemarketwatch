-- Ruling 57 (owner 2026-11-30): C9 candidates of the 24 Ares positions now fund_interest (category_fund_vehicle_step_from debt_security),
-- per rule key, printed instrument text, field and quarter: value before -> after (millions) and the position's fair value (millions).
with cell as (select accession, context_id, any_value(value) as instrument_text from int_text_name_read
              where part = 'instrument_text' and is_published group by all),
fv as (select accession, context_id, value from int_field_corrected where field = 'fair_value')
select v.rule, c.instrument_text, v.field, v.report_date, v.class_basis, count(*) as candidates
    , round(sum(v.value_before) / 1e6, 1) as value_before_m, round(sum(f.value) / 1e6, 1) as fair_value_m
from int_class_value_candidate v
join int_class_position p using (accession, context_id)
left join cell c using (accession, context_id)
left join fv f using (accession, context_id)
where p.category_fund_vehicle_step_from = 'debt_security'
group by all order by 1, 2, 3, 4
