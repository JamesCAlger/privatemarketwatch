{#
  Text slice L task L7: the pieces of the name constraints N1 to N10 that two models or a model and a test must share.

  label_part_rebuild_all(): the labels whose parts do not rebuild the label (constraint N1). Runs macro label_part_rebuild_problems
    on the real labels and parts; the constraint model int_text_name_constraint calls it (and the test of N1 reads that model), so
    the constraint is defined once. One row per failing label: accession, context_id, label, problem.

  page_name_carry_problems(): the positions whose page issuer breaks constraint N3 (a carried issuer comes from a row above, in the
    same schedule, with tagged facts; an own issuer comes from the position's own row). The constraint model calls it (and the test of
    N3 reads that model). One row per problem: accession, context_id, problem.
  Final fix wave (ruling 35): the tests int_label_part_rebuild and int_page_name_carry_source, which ran these macros a second time, are
  removed; one test per hard constraint remains.
#}
{% macro label_part_rebuild_all() %}
{% set lab_sql %}
    -- L11 A1: a label whose cut moved a closing bracket back to the issuer (int_label_part.moved_bracket) leaves that bracket in the text after the
    -- instrument; it is allowed in the gaps and the tail of THAT label only (the part texts stay verbatim slices of the label)
    select r.accession, r.context_id, r.label
        , list_concat(coalesce(from_json(json_extract(s.parameter, '$.separators'), '["VARCHAR"]'), []::VARCHAR[])
                      , case when m.moved is not null then [m.moved] else []::VARCHAR[] end) as separators
    from {{ ref('int_label_read') }} r
    left join {{ ref('stg_reading_rule') }} s on s.rule_id = r.rule_id and s.action = 'label_split'
    left join (select accession, context_id, max(moved_bracket) as moved from {{ ref('int_label_part') }} group by 1, 2) m
        on m.accession = r.accession and m.context_id = r.context_id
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
-- the page cell table (text slice L task L7 fix round 1, item 7). Final fix wave (ruling 29b): an instrument from its own column must EQUAL
-- a cell after trimming; a cut is only CONTAINED, which is true by construction (macro name_instrument_in_row). Measured 0 not found of
-- 41,831 (39,723 from a column, 2,108 cut; scripts/text/q_lf_n3_instrument.sql)
select n.accession, n.context_id, 'instrument text not in the position row'
from {{ ref('int_page_name_cell') }} n
where n.instrument_origin is not null
  and not exists (select 1 from {{ ref('int_page_cell_column') }} cc
                  where cc.accession = n.accession and cc.row_index = n.row_index
                    and {{ name_instrument_in_row('n.instrument_origin', 'n.instrument_text', 'cc.text') }})
{% endmacro %}

{#
  name_constraint_fails(name): the failed rows of one constraint of int_text_name_constraint, for the tests of N1 and N3 (N2 is tested on
  the published basis after corrections since the final fix wave: tests/int_name_corrected_n2.sql).

  Final fix wave (2026-11-28):
  name_n6_result(has_debt_word, has_fact, has_nonzero_fact, fair_value_not_positive) and name_n6_reason(...): constraint N6 on one row.
    not_applicable  no debt word in the instrument text
    fail            no principal, rate or spread on the row (reason 'debt words and no principal, rate or spread'); or (ruling 29a) every
                    such fact on the row is ZERO and the fair value is not above zero (reason 'debt words and only zero principal, rate
                    or spread; fair value not above zero'): listed with the possibly unfunded rows (consistent with an unfunded
                    commitment line, not proven), no longer passed
    pass            otherwise: a non-zero fact, or zero facts on a row whose fair value is above zero (a zero still counts as present there)
    Cases: tests/int_text_name_constraint_cases.sql.
  name_instrument_in_row(origin, instrument, cell_text): constraint N3's instrument check on one cell (ruling 29b). An instrument read from
    its own column (origin 'column') must EQUAL a cell of the position's own row after trimming, the cell taken as the page rule takes it
    (macro name_norm: trailing footnote marks removed, white space runs made one space, ends trimmed). Any other origin (a cut from the issuer
    cell) needs only to be CONTAINED in a cell: true by construction, since the cut text is a piece of the issuer cell of that row, so for
    a cut the check shows only that the cut came from the own row's issuer cell. Cases: tests/int_text_name_constraint_cases.sql.
#}
{% macro name_n6_result(has_debt_word, has_fact, has_nonzero_fact, fair_value_not_positive) %}
case
    when not coalesce({{ has_debt_word }}, false) then 'not_applicable'
    when not coalesce({{ has_fact }}, false) then 'fail'
    when not coalesce({{ has_nonzero_fact }}, false) and coalesce({{ fair_value_not_positive }}, false) then 'fail'
    else 'pass'
end
{% endmacro %}

{% macro name_n6_reason(has_debt_word, has_fact, has_nonzero_fact, fair_value_not_positive) %}
case
    when not coalesce({{ has_debt_word }}, false) then null
    when not coalesce({{ has_fact }}, false) then 'debt words and no principal, rate or spread'
    when not coalesce({{ has_nonzero_fact }}, false) and coalesce({{ fair_value_not_positive }}, false)
        then 'debt words and only zero principal, rate or spread; fair value not above zero'
end
{% endmacro %}

{% macro name_instrument_in_row(origin, instrument, cell_text) %}
case when {{ origin }} = 'column' then {{ name_norm(cell_text, name_mark_pattern()) }} = trim({{ instrument }})
     else contains({{ cell_text }}, {{ instrument }}) end
{% endmacro %}
{% macro name_constraint_fails(name) %}
select accession, context_id, cik, report_date, reason
from {{ ref('int_text_name_constraint') }}
where constraint_name = '{{ name }}' and result = 'fail'
{% endmacro %}

{#
  name_row_facts(pos): the TAGGED and read facts on a position's row, one row per row of the relation `pos` (accession, context_id): the
  one definition that constraints N6 and N7 (int_text_name_constraint) and K1 to K10 (int_text_class_constraint, text slice C task C8)
  share. Tagged: int_field_normalised, status normalised, value not null. Read: int_text_rate_read. A tagged or read ZERO counts as
  present (has_nonzero_fact tells a zero from a value). Columns: has_principal, has_rate, has_spread, has_nonzero_fact,
  fair_value_not_positive (N6, N7; unchanged by C8), and for C8 has_shares (a tagged share count), has_principal_nonzero (a tagged principal that is not zero, fix round 1) and has_reference_rate (a read
  reference rate). Never production.
#}
{% macro name_row_facts(pos) %}
with tag as (
    select n.accession, n.context_id
        , bool_or(n.field in ('principal_amount', 'principal_amount_usd') and n.status = 'normalised' and n.value is not null)
            as tag_principal
        , bool_or(n.field in ('interest_rate', 'interest_rate_cash', 'pik_rate') and n.status = 'normalised' and n.value is not null)
            as tag_rate
        , bool_or(n.field = 'spread' and n.status = 'normalised' and n.value is not null) as tag_spread
        , bool_or(n.field = 'shares' and n.status = 'normalised' and n.value is not null) as tag_shares
        , bool_or(n.field in ('principal_amount', 'principal_amount_usd') and n.status = 'normalised' and n.value is not null and n.value <> 0)
            as tag_principal_nonzero
        , bool_or(n.field in ('principal_amount', 'principal_amount_usd', 'interest_rate', 'interest_rate_cash', 'pik_rate', 'spread')
                  and n.status = 'normalised' and n.value is not null and n.value <> 0) as tag_nonzero
        , max(n.value) filter (where n.field = 'fair_value' and n.status = 'normalised') as fair_value
    from {{ ref('int_field_normalised') }} n
    group by 1, 2
)

select p.accession, p.context_id
    , coalesce(t.tag_principal, false) as has_principal
    , coalesce(t.tag_rate, false) or coalesce(coalesce(r.all_in_rate, r.cash_rate, r.pik_rate) is not null, false) as has_rate
    , coalesce(t.tag_spread, false) or coalesce(coalesce(r.spread, r.spread_cash, r.pik_spread) is not null, false) as has_spread
    -- final fix wave (ruling 29a): a principal, rate or spread fact that is not zero, tagged or read
    , coalesce(t.tag_nonzero, false)
      or coalesce(coalesce(r.all_in_rate, 0) <> 0 or coalesce(r.cash_rate, 0) <> 0 or coalesce(r.pik_rate, 0) <> 0
                  or coalesce(r.spread, 0) <> 0 or coalesce(r.spread_cash, 0) <> 0 or coalesce(r.pik_spread, 0) <> 0, false)
        as has_nonzero_fact
    , coalesce(t.fair_value <= 0, false) as fair_value_not_positive
    , coalesce(t.tag_shares, false) as has_shares
    , coalesce(t.tag_principal_nonzero, false) as has_principal_nonzero
    , coalesce(r.reference_rate is not null, false) as has_reference_rate
from {{ pos }} p
left join tag t on t.accession = p.accession and t.context_id = p.context_id
left join {{ ref('int_text_rate_read') }} r on r.accession = p.accession and r.context_id = p.context_id
{% endmacro %}
