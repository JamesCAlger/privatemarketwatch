{#
  Text slice L task L7: the pieces of the name constraints N1 to N10 that two models or a model and a test must share.

  label_part_rebuild_all(): the labels whose parts do not rebuild the label (constraint N1). Runs macro label_part_rebuild_problems
    on the real labels and parts; the test int_label_part_rebuild and the constraint model int_text_name_constraint both call it, so
    the constraint is defined once. One row per failing label: accession, context_id, label, problem.

  page_name_carry_problems(): the positions whose page issuer breaks constraint N3 (a carried issuer comes from a row above, in the
    same schedule, with tagged facts; an own issuer comes from the position's own row). The test int_page_name_carry_source and the
    constraint model both call it. One row per problem: accession, context_id, problem.
#}
{% macro label_part_rebuild_all() %}
{% set lab_sql %}
    select r.accession, r.context_id, r.label
        , coalesce(from_json(json_extract(s.parameter, '$.separators'), '["VARCHAR"]'), []::VARCHAR[]) as separators
    from {{ ref('int_label_read') }} r
    left join {{ ref('stg_reading_rule') }} s on s.rule_id = r.rule_id and s.action = 'label_split'
{% endset %}
{% set parts_sql %}
    select p.accession, p.context_id, p.part, p.text, p.part_start, p.part_end
        , case when p.part = 'affiliation_marker' and l.affiliation_lead_start is not null
                    and l.affiliation_lead_start < l.affiliation_start
               then substr(l.label, l.affiliation_lead_start, l.affiliation_start - l.affiliation_lead_start) end as lead_text
    from {{ ref('int_label_part') }} p
    join {{ ref('int_label') }} l on l.accession = p.accession and l.context_id = p.context_id
{% endset %}
{{ label_part_rebuild_problems(lab_sql, parts_sql) }}
{% endmacro %}

{% macro page_name_carry_problems() %}
select n.accession, n.context_id, 'carried row not above' as problem
from {{ ref('int_page_name_cell') }} n
where n.issuer_origin = 'carried' and n.issuer_row >= n.row_index
union all
select n.accession, n.context_id, 'carried row in another schedule'
from {{ ref('int_page_name_cell') }} n
join {{ ref('stg_filed_document_row') }} d on d.accession = n.accession and d.row_index = n.issuer_row
join {{ ref('int_page_schedule') }} s on s.accession = d.accession and s.table_index = d.table_index
where n.issuer_origin = 'carried' and s.schedule_seq <> n.schedule_seq
union all
select n.accession, n.context_id, 'carried row has no tagged facts (a heading)'
from {{ ref('int_page_name_cell') }} n
join {{ ref('stg_filed_document_row') }} d on d.accession = n.accession and d.row_index = n.issuer_row
where n.issuer_origin = 'carried' and coalesce(d.fact_count, 0) = 0
union all
select n.accession, n.context_id, 'carried row not found'
from {{ ref('int_page_name_cell') }} n
anti join {{ ref('stg_filed_document_row') }} d on d.accession = n.accession and d.row_index = n.issuer_row
where n.issuer_origin = 'carried'
union all
select n.accession, n.context_id, 'own issuer not from the position row'
from {{ ref('int_page_name_cell') }} n
where n.issuer_origin = 'own' and n.issuer_row <> n.row_index
union all
-- a carried issuer whose text starts with Total or Subtotal is a total row that has facts (text slice L task L4 fix round 1,
-- item 7). Measured 0 in q_l4f_carry_total.sql; the 9 texts that hold the word "Total" inside a name do not start with it.
select n.accession, n.context_id, 'carried issuer is a total row'
from {{ ref('int_page_name_cell') }} n
where n.issuer_origin = 'carried' and regexp_matches(n.issuer_text, '(?i)^\s*(sub-?)?total\b')
union all
-- the instrument text, where one was read (from a column or cut from the issuer cell), is found in a cell of the position's OWN printed row of
-- the page cell table (text slice L task L7 fix round 1, item 7). Measured 0 not found (q_l7f_instrument_own_row.sql)
select n.accession, n.context_id, 'instrument text not in the position row'
from {{ ref('int_page_name_cell') }} n
where n.instrument_origin is not null
  and not exists (select 1 from {{ ref('int_page_cell_column') }} cc
                  where cc.accession = n.accession and cc.row_index = n.row_index and contains(cc.text, n.instrument_text))
{% endmacro %}

{#
  name_constraint_fails(name): the failed rows of one constraint of int_text_name_constraint, for the tests of N1 to N3.
#}
{% macro name_constraint_fails(name) %}
select accession, context_id, cik, report_date, reason
from {{ ref('int_text_name_constraint') }}
where constraint_name = '{{ name }}' and result = 'fail'
{% endmacro %}
