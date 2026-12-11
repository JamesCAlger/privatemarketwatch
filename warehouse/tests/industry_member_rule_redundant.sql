-- Text slice I task I1: an industry_member rule is written only for a member that does NOT name its industry by string
-- (macros industry_member_name_key and industry_heading_name_key give different keys). A rule for a member that already
-- matches by string adds nothing and hides that the string test passes. Ceiling 0, error.
select rule_id, cik, member, industry_printed
    , {{ industry_member_name_key('member') }} as member_name_key
from {{ ref('int_industry_member_rule') }}
where {{ industry_member_name_key('member') }} = {{ industry_heading_name_key('industry_printed') }}
