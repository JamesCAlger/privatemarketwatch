{#- Footnote statuses slice, spec section 3. The header layouts of the funds' commitments tables, from a header row's cells joined by
' | '. Null: not a commitments table. two_dates is the older layout: one amount column for this period, one for the prior one. -#}
{% macro commitment_table_layout(header) -%}
case
    when regexp_matches({{ header }}, '(?i)commitment type.*commitment') then 'by_facility'
    when regexp_matches({{ header }}, '(?i)less: funded (equity )?commitments') then 'by_company'
    when regexp_matches({{ header }}, '(?i)^portfolio company \| investment \| [a-z]+ \d+, \d{4} \| [a-z]+ \d+, \d{4}') then 'two_dates'
end
{%- endmacro %}

{#- The key a company name is compared by: lower case; bracketed parts (dba, fka, footnote numbers) and asterisks dropped; punctuation
to spaces. Legal words are KEPT: dropping them would join two companies of one family. -#}
{% macro commitment_company_key(expr) -%}
nullif(trim(regexp_replace(regexp_replace(lower({{ expr }}), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '')
{%- endmacro %}

{#- A looser key for the COMPARISON of a marked position with the commitments table, never for identity. From the strict key: a leading "the" is
dropped, then these words at the END of the name, repeatedly (inc, incorporated, llc, ltd, limited, corp, corporation, lp, l p, plc, s a r l,
s r l, sarl, sas), then the spaces. Null when nothing is left. It can join two legal forms of one name (measured: 13 pairs, one of them L.P.
against LLC), which can hide a disagreement and cannot create one. -#}
{% macro commitment_company_loose_key(key) -%}
nullif(replace(regexp_replace(regexp_replace({{ key }}, '^the ', ''), '(^| )(inc|incorporated|llc|ltd|limited|corp|corporation|lp|l p|plc|s a r l|s r l|sarl|sas)( (inc|incorporated|llc|ltd|limited|corp|corporation|lp|l p|plc|s a r l|s r l|sarl|sas))*$', ''), ' ', ''), '')
{%- endmacro %}

{#- Is this row a company of the CURRENT period? cells: the row's non-empty cells without currency signs. A row with one cell is a
heading; totals, bracketed captions, deductions and amounts (a key with no letter) are not companies; in two_dates the first amount must hold a digit (a dash means
the company has only a prior-period amount). -#}
{% macro commitment_company_row(layout, cells) -%}
coalesce(
    len({{ cells }}) >= 2
    and not regexp_matches(lower({{ cells }}[1]), '^((totals?|less)\b|\()')
    and length({{ commitment_company_key(cells ~ '[1]') }}) > 2
    and regexp_matches({{ commitment_company_key(cells ~ '[1]') }}, '[a-z]')
    and ({{ layout }} <> 'two_dates' or regexp_matches({{ cells }}[3], '\d'))
    , false)
{%- endmacro %}
