{#
  Text slice L task L3: the text of capture group `idx` of `pattern` on `txt`. DuckDB's regexp_extract needs a constant
  group number, so a group number held in a column is read through a case over 1 to 8. regexp_extract searches (a lazy
  group would stop at one character), so the pattern is anchored at both ends: a rule matches the whole text, as in
  regexp_full_match. A rule with more than 8 groups
  is not read (tests/label_split_part_count.sql fails first).
#}
{% macro label_group(txt, pattern, idx) %}
case {{ idx }}
{% for i in range(1, 9) %}
    when {{ i }} then regexp_extract({{ txt }}, '^(?:' || {{ pattern }} || ')$', {{ i }})
{% endfor %}
end
{% endmacro %}
