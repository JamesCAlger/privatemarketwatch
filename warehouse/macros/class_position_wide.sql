{#
  Text slice C task C10 (2026-11-29): the position's class fields side by side, ONE definition for the two position models that read class rows
  (int_class_position_read, int_class_read_basis). Input: a relation or CTE name with the columns of int_text_class_read (accession,
  context_id, field, value, status, source, grade, rule_id, read_by). Output: one row per position with category, its status, source,
  grade and rule id, lien and its status, instrument_type and its status, issuer_kind and its source, read_by. No roll-up here: the roll-up
  is looked up by the model with the issuer kind it uses (company where the read states none).
#}
{% macro class_position_wide(rows) %}
(
    select accession, context_id, any_value(read_by) as read_by
        , any_value(value) filter (where field = 'category') as category
        , any_value(status) filter (where field = 'category') as category_status
        , any_value(source) filter (where field = 'category') as category_source
        , any_value(grade) filter (where field = 'category') as category_grade
        , any_value(rule_id) filter (where field = 'category') as category_rule_id
        -- owner ruling of 2026-11-30 (HANDOFF ruling 56): the ownership category the read's fund-vehicle step replaced, else null
        , any_value(fund_vehicle_step_from) filter (where field = 'category') as category_fund_vehicle_step_from
        , any_value(value) filter (where field = 'lien') as lien
        , any_value(status) filter (where field = 'lien') as lien_status
        , any_value(value) filter (where field = 'instrument_type') as instrument_type
        , any_value(status) filter (where field = 'instrument_type') as instrument_type_status
        , any_value(value) filter (where field = 'issuer_kind') as issuer_kind
        , any_value(source) filter (where field = 'issuer_kind') as issuer_kind_source
    from {{ rows }}
    group by 1, 2
)
{% endmacro %}
