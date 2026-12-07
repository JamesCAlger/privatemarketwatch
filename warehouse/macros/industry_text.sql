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

{#
  industry_heading_read(pos, heading) (text slice I task I2, 2026-12-07): the body of int_industry_heading_match (task I1),
  moved here unchanged so that int_industry_corrected_page reads the positions placed after corrections through the same
  definition. pos: a relation with accession, context_id, cik, report_date (one row per position); heading: a relation with
  accession, context_id, heading_level, text (int_position_heading, or macro position_heading run on other placed rows).
  Called as a subquery. Columns and meanings: int_industry_heading_match. heading_key and heading_text are null where no heading
  is kept at the level (task I1 gave the empty text there, against its own header; fixed here, 2026-12-07).
#}
{% macro industry_heading_read(pos, heading) %}
with rule_count as (
    select p.accession, p.context_id, count(r.rule_id) as rules_in_force, min(r.rule_id) as only_rule_id
    from {{ pos }} p
    left join {{ ref('int_industry_heading_rule') }} r
        on r.cik = p.cik and {{ industry_rule_in_force('r', 'p.report_date') }}
    group by p.accession, p.context_id
)

, matched as (
    select p.accession, p.context_id, p.cik, p.report_date, c.rules_in_force
        , case when c.rules_in_force = 1 then c.only_rule_id end as rule_id
    from {{ pos }} p
    join rule_count c on c.accession = p.accession and c.context_id = p.context_id
)

, with_heading as (
    select m.*, r.heading_level
        , h.text as heading_text_printed
        , case when h.text is not null then {{ page_heading_key('h.text') }} end as heading_key
        , case when h.text is not null then {{ industry_text('h.text') }} end as heading_text
    from matched m
    left join {{ ref('int_industry_heading_rule') }} r on r.rule_id = m.rule_id
    left join {{ heading }} h
        on h.accession = m.accession and h.context_id = m.context_id and h.heading_level = r.heading_level
)

, decided as (
    select w.*, n.kind as not_industry_kind
        , case
            when w.rules_in_force = 0 then 'no_rule'
            when w.rules_in_force > 1 then 'several_rules'
            when w.heading_text_printed is null then 'no_heading_at_level'
            when n.heading_key is not null then 'not_industry'
            else 'industry'
          end as heading_reading
    from with_heading w
    left join {{ ref('int_industry_heading_not_industry') }} n
        on n.rule_id = w.rule_id and n.heading_key = w.heading_key
)

select
    accession
    , context_id
    , cik
    , report_date
    , rules_in_force
    , rule_id
    , heading_level
    , heading_text_printed
    , heading_key
    , heading_text
    , heading_reading
    , not_industry_kind
    , case when heading_reading = 'industry' then heading_text end as industry_text
from decided
{% endmacro %}
