{#
  Text slice L task L5: when the printed page and the label "agree" on a name. Defined here once.
  name_norm(expr, mark_pattern): the text with footnote marks removed (the seed page_name_mark_pattern), runs of white space
    made one space and the ends trimmed. Nothing else: no case change, no punctuation change.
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
#}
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
