{#- The wording family of a footnote text (text slice F task F2a, 2026-12-10; FROZEN: a change re-keys every footnote rule).
    A footnote reworded each quarter only by its date, its amounts or its printed number is one family; a rule is keyed on the
    family, never on a footnote's number or row.
    Steps, in order: lower case; a printed number at the very start, '(32)', removed; every English month name replaced by 'M'
    (the verb 'may' too: consistent, harmless); every run of digits with its commas and points replaced by '#'; white space
    runs made one space; ends trimmed.
    It errs toward splitting: a number written in words, another currency sign, a renamed company or one changed word gives a
    new family, which costs a duplicate rule. Two meanings never merge unless they differ only in a number or a date
    (tests/footnote_family_cases.sql holds the cases). -#}
{% macro footnote_family(text) -%}
trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(lower({{ text }}),
    '^\s*\(\s*[0-9]{1,3}\s*\)\s*', ''),
    'january|february|march|april|may|june|july|august|september|october|november|december', 'M', 'g'),
    '[0-9][0-9,.]*', '#', 'g'),
    '\s+', ' ', 'g'))
{%- endmacro %}
