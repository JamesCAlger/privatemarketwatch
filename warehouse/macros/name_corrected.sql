{#
  Text slice L final fix wave (2026-11-28, controller ruling 34): the pieces of the corrected-basis name step that a model and a test,
  or two models, share.

  name_corrected_status(is_published, has_page_row, correction_id, is_withdrawal): the status of a row of int_name_corrected.
    withdrawn    an applied correction withdrew the name
    corrected    an applied correction set the name (also on a position with no printed row: has_page_row says so)
    no_page_row  no applied correction, the position is published after corrections and has no printed row
    read         anything else (the read's value)
  name_corrected_read_reason(is_published, has_page_row, value_read, source_read, label_outcome): the reason of a row with no applied
    correction. Null unless the position is published with no printed row; then
    no_page_row_no_value     the read has no value for the field
    no_page_row_whole_label  the read's value is the label's (source label) and the label is unparsed: the whole-label fallback
    no_page_row_label_read   the read's value is the label's part read by a rule
  name_label_rule_key(): one row per label_split rule and per global default rule: rule_id, rule_key. The key is the first 16 hex
    characters of md5(fund | pattern | part names) for a fund rule and the rule id itself for the global default. It changes with what
    the rule cuts, not with its evidence, dates or examples. The finding models (int_text_name_finding, int_name_corrected_finding)
    key a finding on it, so their ids have one form.
#}
{% macro name_corrected_status(is_published, has_page_row, correction_id, is_withdrawal) %}
case
    when {{ correction_id }} is not null and {{ is_withdrawal }} then 'withdrawn'
    when {{ correction_id }} is not null then 'corrected'
    when coalesce({{ is_published }}, false) and not coalesce({{ has_page_row }}, false) then 'no_page_row'
    else 'read'
end
{% endmacro %}

{% macro name_corrected_read_reason(is_published, has_page_row, value_read, source_read, label_outcome) %}
case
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
