{#
  Text slice L task L6: the text one named part of a proposed label_split pattern cuts out of a text.
  txt, pattern, parts: SQL expressions: the text, the pattern (matched in full, as macro label_group does) and the list of part names in
  group order (VARCHAR[]). part: a literal part name. Returns null when the rule has no such part, when the text does not fit the pattern,
  or when the group matched nothing. The pattern must already be checked to compile (scripts/text/proposals_to_seeds.py does it, and the
  seed carries loader_ok): a pattern that does not compile would stop the whole query.
#}
{% macro name_rule_part(txt, pattern, parts, part) %}
case when list_position({{ parts }}, '{{ part }}') > 0 and regexp_full_match({{ txt }}, {{ pattern }})
     then nullif({{ label_group(txt, pattern, "list_position(" ~ parts ~ ", '" ~ part ~ "')") }}, '') end
{% endmacro %}
