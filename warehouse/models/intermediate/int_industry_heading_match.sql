-- Text slice I task I1 (2026-12-07): each published position against the fund's industry_heading rules. One row per
-- published position (int_row_corrected is_published, all quarters): (accession, context_id).
--
-- rules_in_force  the fund's industry_heading rules in force at the report date (macro industry_rule_in_force)
-- rule_id         the rule, when exactly one is in force; null otherwise
-- heading_level   the rule's industry level
-- heading_text_printed, heading_key, heading_text
--                 the heading int_position_heading keeps at that level above the position: as printed, its page key
--                 (macro page_heading_key) and as the fund's text (macro industry_text: " (continued)" and trailing footnote
--                 marks removed, white space runs one space, case kept). Null when no heading is kept at the level
-- heading_reading no_rule (no rule in force), several_rules (more than one: the loader refuses overlaps, so 0 expected),
--                 no_heading_at_level (the rule matched but no heading is kept at its level: a position placed after
--                 corrections, which int_position_heading does not hold, or a printed row with no heading),
--                 not_industry (the heading key is a not_industry entry of the rule), industry
-- not_industry_kind  the entry's kind when not_industry
-- industry_text   heading_text when heading_reading is industry, else null. A text no rule names is read as printed: the
--                 rule decides only the level and the exceptions, not which words are industries.
-- The acceptance check (test industry_heading_unmatched_fund_ceiling): no_rule and several_rules per fund at or under a
-- ceiling. Reading the heading is not checking it: whether the text names the company's industry is task I3's and the
-- owner's (docs/i1_industry_headings.csv).
with pos as (
    select accession, context_id, cik, report_date
    from {{ ref('int_row_corrected') }}
    where is_published
)

, rule_count as (
    select p.accession, p.context_id, count(r.rule_id) as rules_in_force, min(r.rule_id) as only_rule_id
    from pos p
    left join {{ ref('int_industry_heading_rule') }} r
        on r.cik = p.cik and {{ industry_rule_in_force('r', 'p.report_date') }}
    group by p.accession, p.context_id
)

, matched as (
    select p.accession, p.context_id, p.cik, p.report_date, c.rules_in_force
        , case when c.rules_in_force = 1 then c.only_rule_id end as rule_id
    from pos p
    join rule_count c on c.accession = p.accession and c.context_id = p.context_id
)

, with_heading as (
    select m.*, r.heading_level
        , h.text as heading_text_printed
        , {{ page_heading_key('h.text') }} as heading_key
        , {{ industry_text('h.text') }} as heading_text
    from matched m
    left join {{ ref('int_industry_heading_rule') }} r on r.rule_id = m.rule_id
    left join {{ ref('int_position_heading') }} h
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
