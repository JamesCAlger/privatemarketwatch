-- Text slice I task I1: every not_industry entry of an industry_heading rule matches at least one published position's heading
-- at the rule's level, in the rule's fund and dates (int_industry_heading_match). A dead entry is a key with a typo, or a text
-- the fund no longer prints in those dates; it would let a non-industry text be read as an industry. Ceiling 0, error.
select n.rule_id, n.cik, n.heading_key, n.kind
from {{ ref('int_industry_heading_not_industry') }} n
where not exists (
    select 1 from {{ ref('int_industry_heading_match') }} m
    where m.rule_id = n.rule_id and m.heading_key = n.heading_key
)
