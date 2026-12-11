-- Text slice I task I5 (2026-12-07): the sector mapping rules as typed columns. One row per industry_gics rule of a wrapper copy
-- (drafted by scripts/text/i5_draft_gics_rules.py into scripts/text/industry_gics_rules.json, written into the wrapper copies by
-- scripts/text/industry_rules_to_wrappers.py, loaded by the readings loader, version 17). One row per rule: rule_id.
--
-- A rule maps one fund's printed industry text (industry_key: macro page_heading_key of the text; industry_printed one verbatim
-- spelling) between two dates to a GICS sector and industry group, and to a sub-industry only where the text names one
-- (gics_sub_industry null otherwise). draft_source says how the row was drafted (production's label cache row and its source).
-- No two rules of one fund and key are in force at once (the loader refuses it; test industry_gics_rule_overlap). The names are
-- checked against the GICS list by test industry_gics_rule_names_valid. Every row is a draft: no rule is graded owner here.
select
    rule_id
    , cik
    , json_extract_string(parameter, '$.industry_key') as industry_key
    , json_extract_string(parameter, '$.industry_printed') as industry_printed
    , json_extract_string(parameter, '$.gics_sector') as gics_sector
    , json_extract_string(parameter, '$.gics_industry_group') as gics_industry_group
    , nullif(json_extract_string(parameter, '$.gics_sub_industry'), '') as gics_sub_industry
    , json_extract_string(parameter, '$.draft_source') as draft_source
    , nullif(json_extract_string(parameter, '$.note'), '') as note
    , valid_from
    , valid_to
    , evidence
from {{ ref('stg_reading_rule') }}
where action = 'industry_gics'
