{#
  Text slice C task C5 fix round 1 (controller ruling 23): the normalised form used to compare two texts for drift. Lower case, every
  character other than a-z and 0-9 removed. It is the same idea as the name read's `punctuation_only` test (name_difference in
  name_agree.sql: letters and digits only, case ignored); that macro is a three-way classifier over two columns, not a form of one
  text, so it cannot be called here, and the ruling names a-z0-9, so this form is ASCII only (an accented letter is removed, the
  name read keeps it). One definition: the freshness model calls it for every text-level comparison. Raw text stays in the row for display.
  Returns null for a text with no letter or digit.
#}
{% macro text_alnum_key(expr) %}
nullif(regexp_replace(lower({{ expr }}), '[^a-z0-9]', '', 'g'), '')
{% endmacro %}
