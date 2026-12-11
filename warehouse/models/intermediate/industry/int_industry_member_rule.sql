-- Text slice I task I1 (2026-12-07): the industry member rules as typed columns. One row per industry_member rule of a
-- wrapper copy (scripts/text/industry_rules.json through scripts/text/industry_rules_to_wrappers.py, loader version 16).
-- One row per rule: rule_id.
--
-- A rule says that a tagged industry member (member, as filed: prefix and local name) names the printed industry whose page
-- key is industry_key (macro page_heading_key; industry_printed is one verbatim spelling), in one fund between two dates.
-- Rules exist only for members that name the industry by another word (a generic sector member over the fund's own word,
-- an older industry name). A member whose name already equals the heading by string (macros industry_member_name_key and
-- industry_heading_name_key) has no rule (test industry_member_rule_redundant). A member that names a company or another
-- industry than the heading above its block has no rule either: the industry block check (task I3) lists it. No two rules
-- of one fund and member are in force at once (the loader refuses it; test industry_member_rule_overlap).
select
    rule_id
    , cik
    , json_extract_string(parameter, '$.member') as member
    , json_extract_string(parameter, '$.industry_key') as industry_key
    , json_extract_string(parameter, '$.industry_printed') as industry_printed
    , nullif(json_extract_string(parameter, '$.note'), '') as note
    , valid_from
    , valid_to
    , evidence
from {{ ref('stg_reading_rule') }}
where action = 'industry_member'
