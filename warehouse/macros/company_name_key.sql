{#
  Text slice I task I5b: the key production's company cache (data/output/company_gics_cache.csv) is looked up by. A SQL copy of
  pipeline/gics_classification.py _normalize_company_name (read, not imported or run), step by step:
    1. lower case, then strip white space at both ends (Python str.strip(): every character str.isspace() holds)
    2. up to three times: remove one legal-form word at the end with what stands before it (an optional comma and white
       space) and a trailing full stop and white space (production's _LEGAL_SUFFIXES), then strip again
    3. every white space run to one space, strip
    4. remove trailing '.', ',', ';', ':' and '-' (Python rstrip('.,;:-'); white space this uncovers stays, as in Python)
  An empty result is null: production skips an empty key (no lookup).

  How the regular expression differences are closed (DuckDB's RE2 against Python's re):
    - white space: Python's \s and str.strip() take every Unicode white space; RE2's \s is ASCII only. The class
      company_name_ws lists what Python takes (tab to carriage return with the vertical tab, 0x1c to 0x1f, 0x85, class Z).
    - the word boundary before the legal word: Python's \b is Unicode, RE2's is ASCII. The boundary only counts when no comma
      or white space stands before the word; then the character before must not be a Unicode letter, digit or underscore
      (the second branch of the pattern). The boundary after the word is RE2's: a legal word ending in '.' (l.l.c., p.l.c.,
      n.v., s.a.) can never be followed by a word character AND the end, so it is never removed in either engine
      ('acme, l.l.c.' gives 'acme, l.l.c').
    - Python's pattern is unanchored; here the text before the word is captured, so (?s) lets it hold a line break.
  Not reproduced (measured 0 issuers and 0 cache keys, scripts/text/q_i5b_2_key_edge_cases.sql): Python's case-insensitive
  match folding dotless i and long s to i and s, and Python's two-character lower case of a capital dotted I.
  Production also tries a short name (the text before a loan word such as ', first lien'), the name as filed and the entity
  canonical name when the issuer name misses; the warehouse joins on the issuer name only (task I5b brief).
#}
{% macro company_name_ws() -%}[\t\n\x{0b}\f\r \x{1c}-\x{1f}\x{85}\p{Z}]{%- endmacro %}

{% macro company_name_strip(expr) -%}
regexp_replace({{ expr }}, '^{{ company_name_ws() }}+|{{ company_name_ws() }}+$', '', 'g')
{%- endmacro %}

{% macro company_name_legal_step(expr) -%}
{%- set ws = company_name_ws() -%}
{%- set legal -%}llc|l\.l\.c\.|inc\.?|incorporated|corp\.?|corporation|ltd\.?|limited|l\.p\.?|lp|co\.?|company|holdings|holding|group|enterprises?|plc|p\.l\.c\.|n\.v\.|s\.a\.|ag|gmbh|international|intl\.?{%- endset -%}
{%- set removed -%}regexp_replace({{ expr }}, '(?s)^(?:(.*?)(?:,{{ ws }}*|{{ ws }}+)|(|.*?[^\p{L}\p{N}_]))(?:{{ legal }})\b\.?{{ ws }}*$', '\1\2'){%- endset -%}
{{ company_name_strip(removed) }}
{%- endmacro %}

{% macro company_name_key(expr) -%}
{%- set s0 = company_name_strip("lower(" ~ expr ~ ")") -%}
{%- set s1 = company_name_legal_step(s0) -%}
{%- set s2 = company_name_legal_step(s1) -%}
{%- set s3 = company_name_legal_step(s2) -%}
{%- set collapsed -%}regexp_replace({{ s3 }}, '{{ company_name_ws() }}+', ' ', 'g'){%- endset -%}
nullif(rtrim({{ company_name_strip(collapsed) }}, '.,;:-'), '')
{%- endmacro %}
