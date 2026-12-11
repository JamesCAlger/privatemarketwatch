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

{#
  industry_printed_read() (text slice I task I6, 2026-12-07): the printed part of the industry read, the CTEs pos to text_read of
  int_industry_read_ungraded (task I2), moved here unchanged so that the industry corrections (int_correction_industry) are tested
  against the same definition. int_industry_read_ungraded cannot be read there: its fill reads int_name_corrected, which reads
  int_correction_application, which reads int_correction_industry (a cycle). The printed part reads no correction outcome
  (int_row_corrected for the population, the heading reads, the label parts, the not_industry entries). Called as a subquery.
  One row per position published after corrections, with the columns of the CTE text_read (industry_text, industry_source,
  heading_reading, not_industry_kind, heading_text_printed, label and corrected-page checks, rule and level). Nothing filled.
#}
{% macro industry_printed_read() %}
with pos as (
    select accession, context_id, cik, report_date
    from {{ ref('int_row_corrected') }}
    where is_published
)

, page as (
    select * from {{ ref('int_industry_heading_match') }}
)

, corrected_page as (
    select * from {{ ref('int_industry_corrected_page') }}
)

, chosen as (
    -- the page read leads; the corrected page read is taken only where the page read found no heading at the rule's level
    select p.accession, p.context_id, p.cik, p.report_date
        , m.heading_reading = 'no_heading_at_level' and c.heading_text_printed is not null as use_corrected
        , m.heading_text as page_heading_text
        , m.heading_key as page_heading_key
        , c.heading_text as corrected_page_heading_text
        , c.heading_key as corrected_page_heading_key
        , m.rule_id
        , m.heading_level
        , m.heading_reading as m_reading, c.heading_reading as c_reading
        , m.not_industry_kind as m_kind, c.not_industry_kind as c_kind
        , m.heading_text_printed as m_printed, c.heading_text_printed as c_printed
        , m.industry_text as m_industry, c.industry_text as c_industry
    from pos p
    join page m on m.accession = p.accession and m.context_id = p.context_id
    left join corrected_page c on c.accession = p.accession and c.context_id = p.context_id
)

, heading_read as (
    select accession, context_id, cik, report_date, rule_id, heading_level, page_heading_text, corrected_page_heading_text
        , page_heading_key, corrected_page_heading_key
        , case when use_corrected then 'corrected_page' else 'page' end as read_by
        , case when use_corrected then c_reading else m_reading end as heading_reading
        , case when use_corrected then c_kind else m_kind end as not_industry_kind
        , case when use_corrected then c_printed else m_printed end as heading_text_printed
        , case when use_corrected then corrected_page_heading_text else page_heading_text end as heading_text
        , case when use_corrected then corrected_page_heading_key else page_heading_key end as heading_key
        , case when use_corrected then c_industry else m_industry end as heading_industry_text
    from chosen
)

, label as (
    -- the label's heading part at the rule's industry level (int_label_part part heading_text; only funds whose labels are cut at
    -- the printed headings have one: one fund on 2026-12-07)
    select h.accession, h.context_id
        , {{ industry_text('l.text') }} as label_text
        , {{ page_heading_key('l.text') }} as label_key
        , l.rule_id as label_rule_id
        , n.heading_key is not null as label_not_industry
    from heading_read h
    join {{ ref('int_label_part') }} l
        on l.accession = h.accession and l.context_id = h.context_id and l.part = 'heading_text' and l.level = h.heading_level
    left join {{ ref('int_industry_heading_not_industry') }} n
        on n.rule_id = h.rule_id and n.heading_key = {{ page_heading_key('l.text') }}
    where nullif(trim(l.text), '') is not null
)

, text_read as (
    select h.*
        , l.label_text, l.label_key, l.label_rule_id, coalesce(l.label_not_industry, false) as label_not_industry
        , case
            when h.heading_reading = 'industry' then h.heading_industry_text
            when h.heading_reading = 'no_heading_at_level' and l.label_text is not null and not l.label_not_industry then l.label_text
          end as industry_text
        , case
            when h.heading_reading = 'industry' then 'heading'
            when h.heading_reading = 'no_heading_at_level' and l.label_text is not null and not l.label_not_industry then 'label'
          end as industry_source
        , case
            when l.label_text is null or h.heading_text is null then null
            when l.label_key = h.heading_key then 'agree'
            else 'differ'
          end as label_check
        , case
            when h.page_heading_text is null or h.corrected_page_heading_text is null then null
            when h.page_heading_key = h.corrected_page_heading_key then 'agree'
            else 'differ'
          end as corrected_page_check
    from heading_read h
    left join label l on l.accession = h.accession and l.context_id = h.context_id
)

select * from text_read
{% endmacro %}
