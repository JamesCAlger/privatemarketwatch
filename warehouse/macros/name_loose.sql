{#
  Text slice L task L9: the one loose form of a name, used ONLY inside the comparison with production (cmp_name). It changes no
  stored value anywhere.
  name_loose(expr): lower case, "&" read as "and", then every character that is not a letter or a digit removed (punctuation and
  white space). Two names with the same loose form differ only in case, punctuation, white space or "&" against "and": that is the
  cause `convention`. Two different companies that differ by one word have different loose forms ("Alpha Capital Partners" and
  "Alpha Capital Management"): they are not a convention.
  name_collapse(expr): white space runs made one space and the ends trimmed (the same collapse as name_norm, without the footnote
  mark removal).
#}
{% macro name_loose(expr) %}
lower(regexp_replace(replace({{ expr }}, '&', 'and'), '[^\p{L}\p{N}]', '', 'g'))
{% endmacro %}

{% macro name_collapse(expr) %}
trim(regexp_replace({{ expr }}, '\s+', ' ', 'g'))
{% endmacro %}

{#
  name_decorated(p, y, row_number, marker, affiliation): all arguments are SQL expressions in the loose form (macro name_loose, null
  read as empty). True where p is y, or y followed by the label's row number, marker or affiliation text, or by the row number and then
  the affiliation text or the marker (the decorations int_label takes off a label, which production keeps in a name). Nothing else is
  allowed after y.
#}
{% macro name_decorated(p, y, rn, mk, af) %}
({{ p }} in ({{ y }}, {{ y }} || {{ rn }}, {{ y }} || {{ mk }}, {{ y }} || {{ af }}, {{ y }} || {{ rn }} || {{ af }}, {{ y }} || {{ rn }} || {{ mk }}))
{% endmacro %}

{#
  name_rest_is_decoration(rest, row_number, marker, affiliation): all arguments are SQL expressions in the loose form (null read as
  empty). True where the rest is not empty and is exactly one of the three decorations of the label (row number, marker, affiliation
  text) or two of them one after the other, each once. A rest "11" is not the row number "1": nothing is removed from the middle of the
  rest and no decoration is taken twice.
#}
{% macro name_rest_is_decoration(rest, rn, mk, af) %}
({{ rest }} <> '' and {{ rest }} in ({{ rn }}, {{ mk }}, {{ af }}, {{ rn }} || {{ mk }}, {{ mk }} || {{ rn }}, {{ rn }} || {{ af }}, {{ af }} || {{ rn }}, {{ mk }} || {{ af }}, {{ af }} || {{ mk }}))
{% endmacro %}
