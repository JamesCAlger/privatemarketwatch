{#
  Text slice L final fix wave (2026-11-28, controller ruling 34): the pieces of the corrected-basis name step that a model and a test,
  or two models, share.

  name_corrected_status(is_published, has_page_row, correction_id, is_withdrawal, page_row_found_by): the status of a row of
    int_name_corrected.
    withdrawn    an applied correction withdrew the name
    corrected    an applied correction set the name (also on a position with no printed row, or one placed after corrections:
                 has_page_row and page_row_found_by say so)
    page_row_after_corrections  (L11 part B) no applied correction, and the position's printed row was found after corrections
                 (page_row_found_by 'after_corrections': int_name_corrected_page_cell placed it on one row)
    no_page_row  no applied correction, the position is published after corrections and has no printed row
    read         anything else (the read's value)
  name_corrected_read_reason(is_published, has_page_row, value_read, source_read, label_outcome, page_row_found_by, page_value,
    page_withholds): the reason of a row with no applied correction.
    Where page_row_found_by is 'after_corrections' (L11 part B; page_value is the page value read from the row found after corrections,
    page_withholds true where the field is the instrument and that row's page rule has no instrument column, ruling 19):
    after_corrections_page        the page gives the value (published, graded untested)
    after_corrections_no_value    neither the page nor the read gives a value
    after_corrections_withheld    the page gives none and the label's instrument is withheld (ruling 19: never published)
    after_corrections_whole_label the page gives none and the read's value is the whole unparsed label (the fallback)
    after_corrections_label_read  the page gives none and the read's value is the label's part read by a rule
    Else null unless the position is published with no printed row; then
    no_page_row_no_value     the read has no value for the field
    no_page_row_whole_label  the read's value is the label's (source label) and the label is unparsed: the whole-label fallback
    no_page_row_label_read   the read's value is the label's part read by a rule
  name_label_rule_key(): one row per label_split rule and per global default rule: rule_id, rule_key. The key is the first 16 hex
    characters of md5(fund | pattern | part names) for a fund rule and the rule id itself for the global default. It changes with what
    the rule cuts, not with its evidence, dates or examples. The finding models (int_text_name_finding, int_name_corrected_finding)
    key a finding on it, so their ids have one form.
#}
{% macro name_corrected_status(is_published, has_page_row, correction_id, is_withdrawal, page_row_found_by) %}
case
    when {{ correction_id }} is not null and {{ is_withdrawal }} then 'withdrawn'
    when {{ correction_id }} is not null then 'corrected'
    when {{ page_row_found_by }} = 'after_corrections' then 'page_row_after_corrections'
    when coalesce({{ is_published }}, false) and not coalesce({{ has_page_row }}, false) then 'no_page_row'
    else 'read'
end
{% endmacro %}

{# The page of a newly placed position, read before applying corrections to its names. #}
{% macro name_after_page() %}
select n.accession, n.context_id, f.field
    , nullif({{ name_norm("case f.field when 'issuer' then n.issuer_text else n.instrument_text end", name_mark_pattern()) }}, '') as page_value
    , n.rule_id as page_rule_id
    , f.field = 'instrument_text' and r.rule_id is not null and r.instrument_column is null as page_withholds
    , f.field = 'issuer' and coalesce(n.bracket_moved, false) as page_bracket_moved
from {{ ref('int_name_corrected_page_cell') }} n
cross join (values ('issuer'), ('instrument_text')) f(field)
left join {{ ref('int_page_name_rule') }} r on r.rule_id = n.rule_id
where n.placement_status = 'one_row'
{% endmacro %}

{% macro name_value_before(read_value, page_value, page_withholds) %}
case
    when {{ page_value }} is not null then {{ page_value }}
    when {{ page_withholds }} then null
    else {{ read_value }}
end
{% endmacro %}

{% macro name_corrected_read_reason(is_published, has_page_row, value_read, source_read, label_outcome, page_row_found_by, page_value,
    page_withholds) %}
case
    when {{ page_row_found_by }} = 'after_corrections' then case
        when {{ page_value }} is not null then 'after_corrections_page'
        when {{ value_read }} is null then 'after_corrections_no_value'
        when {{ page_withholds }} then 'after_corrections_withheld'
        when {{ source_read }} = 'label' and {{ label_outcome }} = 'unparsed' then 'after_corrections_whole_label'
        else 'after_corrections_label_read'
    end
    when not (coalesce({{ is_published }}, false) and not coalesce({{ has_page_row }}, false)) then null
    when {{ value_read }} is null then 'no_page_row_no_value'
    when {{ source_read }} = 'label' and {{ label_outcome }} = 'unparsed' then 'no_page_row_whole_label'
    else 'no_page_row_label_read'
end
{% endmacro %}

{% macro name_label_rule_key() %}
select rule_id, left(md5(concat_ws('|', cik, coalesce(json_extract_string(parameter, '$.pattern'), ''),
    coalesce(cast(json_extract(parameter, '$.parts') as varchar), ''))), 16) as rule_key
from {{ ref('stg_reading_rule') }}
where action = 'label_split'
union all
select rule_id, rule_id from {{ ref('label_split_default') }}
{% endmacro %}

{#
  name_page_rule_key() (L11 part B): one row per label_source rule: rule_id, rule_key. The key is the first 16 hex characters of
  md5(fund | table signature | issuer column | instrument column | carry | separator): it changes with what the page rule reads, not with
  its evidence, dates or examples. The expression int_text_name_finding has used since task L5, moved here so that
  int_name_corrected_finding keys its page-against-label findings the same way.
#}
{% macro name_page_rule_key() %}
select rule_id, left(md5(concat_ws('|', cik, table_signature, issuer_column, coalesce(instrument_column, ''), carry,
    coalesce(cut_separator, ''))), 16) as rule_key
from {{ ref('int_page_name_rule') }}
{% endmacro %}
