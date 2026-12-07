{#
  Text slice I task I1: the industry text and the string keys of the industry rules. Defined once; used by
  int_industry_heading_match, the industry rule tests and (tasks I2, I3) the industry read and the industry block check.

  industry_text(expr): a heading text as the fund's industry, as printed: white space runs made one space (macro page_text),
    trailing footnote marks removed (macro name_norm with name_mark_pattern), then a trailing ' (continued)' in any case (also
    the typo '(continued0'), then trailing marks again; case kept. "Software (continued)" gives "Software". Bracketed text
    that is not a trailing digit mark stays ("Airlines (Passenger Airlines)").
  industry_rule_in_force(r, report_date): the rule (alias r of int_industry_heading_rule or int_industry_member_rule) is in
    force at the report date; an open start or end is unbounded.
  industry_heading_name_key(expr): a heading text reduced for the member string test: macro page_heading_key, then every
    character that is not a lower case letter or digit removed, and the letters 'and' removed wherever they stand.
  industry_member_name_key(expr): a filed member ('us-gaap:HealthcareSectorMember') reduced the same way: the prefix, a
    trailing 'Member' and then a trailing 'Sector' removed, lower case, then as above. A member names a heading by string
    when the two keys are equal ('x:AirFreightLogisticsSectorMember' and "Air Freight & Logistics" both give
    'airfreightlogistics'). A string test, not a reading of meaning; a member that does not pass it names the heading only
    through an industry_member rule.
#}
{% macro industry_text(expr) -%}
{%- set marks_off -%}{{ name_norm(page_text(expr), name_mark_pattern()) }}{%- endset -%}
{%- set continued_off -%}regexp_replace({{ marks_off }}, '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'){%- endset -%}
{{ name_norm(continued_off, name_mark_pattern()) }}
{%- endmacro %}

{% macro industry_rule_in_force(r, report_date) -%}
(({{ r }}.valid_from is null or {{ report_date }} >= {{ r }}.valid_from) and ({{ r }}.valid_to is null or {{ report_date }} <= {{ r }}.valid_to))
{%- endmacro %}

{% macro industry_heading_name_key(expr) -%}
regexp_replace({{ page_heading_key(expr) }}, '[^a-z0-9]|and', '', 'g')
{%- endmacro %}

{% macro industry_member_name_key(expr) -%}
regexp_replace(lower(regexp_replace(regexp_replace(split_part({{ expr }}, ':', 2), 'Member$', ''), 'Sector$', '')), '[^a-z0-9]|and', '', 'g')
{%- endmacro %}
