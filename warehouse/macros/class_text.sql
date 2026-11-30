{#
  Text slice C task C3: the class vocabulary keys and how a class_text rule is matched. Defined once; used by int_class_text_coverage,
  int_class_text_screen, the tests, and (task C4) the class read. No second normalisation: both keys are the page models' own macros.

  class_text_key_instrument(expr): the match key of an instrument text. The published instrument text (int_name_corrected.value) is
    already name_norm'd (trailing footnote marks removed, white space runs made one space, ends trimmed); name_norm is applied again
    (it changes nothing on a normalised text) and the result is case-folded with lower().
  class_text_key_heading(expr): the match key of a heading text: macro page_heading_key, the key int_page_heading.norm_text holds
    (lower case; the word 'continued' with its brackets removed; bracketed marks of 1 to 3 letters or digits removed; every white
    space removed). Two spellings that differ only in spacing, case, '(continued)' or a bracketed mark are one text.
  class_text_rule_in_force(r, report_date): the rule (alias r of int_class_text_rule) is in force at the report date (open ends).
  class_text_rule_fires(r, heading_category): the rule fires under a heading of this category: an unconditional rule (empty
    under_category) always; a conditional rule only when the heading category is one of its list. A null heading category never
    satisfies a condition.
#}
{% macro class_text_key_instrument(expr) %}
lower({{ name_norm(expr, name_mark_pattern()) }})
{% endmacro %}

{% macro class_text_key_heading(expr) %}
{{ page_heading_key(expr) }}
{% endmacro %}

{% macro class_text_rule_in_force(r, report_date) %}
(({{ r }}.valid_from is null or {{ report_date }} >= {{ r }}.valid_from) and ({{ r }}.valid_to is null or {{ report_date }} <= {{ r }}.valid_to))
{% endmacro %}

{% macro class_text_rule_fires(r, heading_category) %}
(len(coalesce({{ r }}.under_category, []::varchar[])) = 0 or coalesce(list_contains({{ r }}.under_category, {{ heading_category }}), false))
{% endmacro %}
