-- Text slice I task I1 (2026-12-07): the heading texts at a fund's industry level that are not industries, one row per
-- not_industry entry of an industry_heading rule (int_industry_heading_rule). One row per (rule_id, heading_key).
--   heading_key   the heading's page key (macro page_heading_key: lower case, 'continued' and bracketed marks of 1 to 3
--                 letters or digits removed, no white space); matched exactly on the key of a heading at the rule's level
--   kind          what the text is: cash, commitments, joint_venture, section, structured_finance or vehicle_or_financing
--   text_printed  one verbatim spelling (test industry_heading_not_industry_key_matches_printed checks the key against it)
-- The entry applies only in its rule's fund and dates (valid_from, valid_to copied from the rule).
with entry as (
    select rule_id, cik, valid_from, valid_to
        , unnest(cast(json_extract(parameter, '$.not_industry') as struct("key" varchar, kind varchar, text_printed varchar)[])) as e
    from {{ ref('stg_reading_rule') }}
    where action = 'industry_heading'
)

select
    rule_id
    , cik
    , e."key" as heading_key
    , e.kind as kind
    , e.text_printed as text_printed
    , valid_from
    , valid_to
from entry
