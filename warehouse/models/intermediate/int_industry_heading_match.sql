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
-- Text slice I task I2 (2026-12-07): the reading is macro industry_heading_read (macros/industry_text.sql), moved there
-- unchanged; int_industry_corrected_page calls it for the positions placed after corrections.
with pos as (
    select accession, context_id, cik, report_date
    from {{ ref('int_row_corrected') }}
    where is_published
)

select * from (
{{ industry_heading_read('pos', ref('int_position_heading')) }}
)
