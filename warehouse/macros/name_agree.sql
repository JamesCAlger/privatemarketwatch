{#
  Text slice L task L5: when the printed page and the label "agree". Defined here once.
  name_mark_pattern(): the one definition of a footnote mark, a SQL scalar subquery: the seed row footnote_digit_mark_trailing of
    page_name_mark_pattern (one or more bracketed numbers of one to three digits that END the text). It is the row the page
    models use (int_page_name_cell). A bracket inside a name ("Fund (2) Holdings LLC") is kept, on both sides.
  name_norm(expr, mark_pattern): the text with trailing footnote marks removed, runs of white space made one space and the ends
    trimmed. Nothing else: no case change, no punctuation change. Whether runs of white space should be kept as printed is an open
    owner question (baseline section 5).
  name_difference(page, label): both arguments already normalised by name_norm. Returns one of
    agree             equal
    case_only         equal when case is ignored
    punctuation_only  equal when case, punctuation and spacing are ignored (letters and digits only)
    label_longer      the page text is a prefix of the label's text
    page_longer       the label's text is a prefix of the page text
    different         none of these
  Only 'agree' counts as agreement. A difference in case or punctuation is a disagreement, classified, not excused.
  The row number, the affiliation text and the marker are not part of either text: int_label located them and the label's
  parts leave them out (a label read as a whole takes its core, the label without them).
  Agreement is consistency between two readings of text the same filer typed, not correctness.

  name_label_parts(): every part of every label (int_label_part) with its text normalised (a label read as a whole is taken as its
    core), cik and report date of the label, and is_published (the label's context is a published position of int_page_name_cell).
  name_two_source(): one row per (accession, context_id, part) for the parts issuer and instrument_text, with the page value (the
    page's issuer_text or instrument_text, normalised), its rule and grade, the label's value and rule, and
    page_rule_no_instrument (the page rule that read the position has no instrument column: owner ruling, controller ruling 19),
    cell_tail (the text after a refused cut, int_page_name_cell.cell_instrument_tail, held beside the field). Used by
    int_text_name_read and int_text_name_withheld, so both see the same rows.
#}
{% macro name_mark_pattern() %}
(select pattern from {{ ref('page_name_mark_pattern') }} where pattern_id = 'footnote_digit_mark_trailing')
{% endmacro %}

{% macro name_norm(expr, mark_pattern) %}
trim(regexp_replace(regexp_replace({{ expr }}, {{ mark_pattern }}, '', 'g'), '\s+', ' ', 'g'))
{% endmacro %}

{% macro name_difference(page, label) %}
case
    when {{ page }} = {{ label }} then 'agree'
    when lower({{ page }}) = lower({{ label }}) then 'case_only'
    when lower(regexp_replace({{ page }}, '[^\p{L}\p{N}]', '', 'g')) = lower(regexp_replace({{ label }}, '[^\p{L}\p{N}]', '', 'g'))
        then 'punctuation_only'
    when starts_with({{ label }}, {{ page }}) then 'label_longer'
    when starts_with({{ page }}, {{ label }}) then 'page_longer'
    else 'different'
end
{% endmacro %}

{% macro name_label_parts() %}
{% set mark = name_mark_pattern() %}
select
    p.accession, p.context_id, l.cik, l.report_date, p.part, p.level, p.rule_id, p.grade
    -- L11 A1: an issuer whose cut moved a closing bracket back (int_label_part.moved_bracket) is published with it; the part's own text is the
    -- verbatim slice of the label, the bracket is put back here
    , nullif({{ name_norm("case when p.text = l.label then r.core when p.part = 'issuer' then p.text || coalesce(p.moved_bracket, '') else p.text end", mark) }}, '') as text
    , pc.accession is not null as is_published
    , p.moved_bracket is not null as bracket_moved
from {{ ref('int_label_part') }} p
join {{ ref('int_label_read') }} r on r.accession = p.accession and r.context_id = p.context_id
join {{ ref('int_label') }} l on l.accession = p.accession and l.context_id = p.context_id
left join {{ ref('int_page_name_cell') }} pc on pc.accession = p.accession and pc.context_id = p.context_id
{% endmacro %}

{% macro name_two_source() %}
{% set mark = name_mark_pattern() %}
with ctx as (
    select accession, context_id, cik, report_date, true as is_published from {{ ref('int_page_name_cell') }}
    union
    select accession, context_id, cik, report_date, false from {{ ref('int_label') }}
)

, ctx_one as (
    select accession, context_id, min(cik) as cik, min(report_date) as report_date, bool_or(is_published) as is_published
    from ctx group by 1, 2
)

, lpart as (
    {{ name_label_parts() }}
)

, pc as (
    select n.*, r.rule_id is not null and r.instrument_column is null as no_instrument_column
    from {{ ref('int_page_name_cell') }} n
    left join {{ ref('int_page_name_rule') }} r on r.rule_id = n.rule_id
)

select c.accession, c.context_id, c.cik, c.report_date, c.is_published, 'issuer' as part
    , nullif({{ name_norm('pc.issuer_text', mark) }}, '') as page_value
    , pc.rule_id as page_rule_id, pc.grade as page_grade
    , lp.text as label_value, lp.rule_id as label_rule_id
    , false as page_rule_no_instrument, null::varchar as cell_tail
    , coalesce(pc.bracket_moved, false) as page_bracket_moved, coalesce(lp.bracket_moved, false) as label_bracket_moved
from ctx_one c
left join pc on pc.accession = c.accession and pc.context_id = c.context_id
left join lpart lp on lp.accession = c.accession and lp.context_id = c.context_id and lp.part = 'issuer'
union all
select c.accession, c.context_id, c.cik, c.report_date, c.is_published, 'instrument_text'
    , nullif({{ name_norm('pc.instrument_text', mark) }}, '')
    , pc.rule_id, pc.grade
    , lp.text, lp.rule_id
    , coalesce(pc.no_instrument_column, false), nullif({{ name_norm('pc.cell_instrument_tail', mark) }}, '')
    , coalesce(pc.bracket_moved, false), coalesce(lp.bracket_moved, false)
from ctx_one c
left join pc on pc.accession = c.accession and pc.context_id = c.context_id
left join lpart lp on lp.accession = c.accession and lp.context_id = c.context_id and lp.part = 'instrument_text'
{% endmacro %}
