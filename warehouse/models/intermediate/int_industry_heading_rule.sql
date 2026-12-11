-- Text slice I task I1 (2026-12-07): the industry heading rules as typed columns. One row per industry_heading rule of a
-- wrapper copy (written by scripts/text/industry_rules_to_wrappers.py from scripts/text/industry_rules.json, loaded by the
-- readings loader, version 16, as stg_reading_rule rows whose parameter is canonical JSON). One row per rule: rule_id.
--
-- A rule says, for one fund between two dates, which printed heading level carries the industry (heading_level, the level of
-- int_page_heading / int_position_heading). A heading at that level is the industry as printed (macro industry_text) unless
-- its key is one of the rule's not_industry entries (model int_industry_heading_not_industry). No two rules of one fund are in
-- force at once (the loader refuses it; test industry_heading_rule_overlap checks the loaded rows). Which heading is an
-- industry is a judgement from query output; no page was read by a person.
select
    rule_id
    , cik
    , cast(json_extract(parameter, '$.level') as integer) as heading_level
    , cast(json_array_length(parameter, '$.not_industry') as integer) as not_industry_count
    , nullif(json_extract_string(parameter, '$.note'), '') as note
    , valid_from
    , valid_to
    , evidence
from {{ ref('stg_reading_rule') }}
where action = 'industry_heading'
