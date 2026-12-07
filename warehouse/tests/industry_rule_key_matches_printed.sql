-- Text slice I task I1: every key of an industry rule is its printed spelling put through macro page_heading_key, the key
-- the match uses (a not_industry entry's heading_key against its text_printed; an industry_member rule's industry_key against
-- its industry_printed; task I5: an industry_gics rule's industry_key against its industry_printed). Ceiling 0, error: a key
-- typed by hand that the macro would not give could never match a heading.
select 'industry_heading' as kind, rule_id, cik, heading_key as rule_key, text_printed as printed
from {{ ref('int_industry_heading_not_industry') }}
where heading_key is distinct from {{ page_heading_key('text_printed') }}
union all
select 'industry_member', rule_id, cik, industry_key, industry_printed
from {{ ref('int_industry_member_rule') }}
where industry_key is distinct from {{ page_heading_key('industry_printed') }}
union all
select 'industry_gics', rule_id, cik, industry_key, industry_printed
from {{ ref('int_industry_gics_rule') }}
where industry_key is distinct from {{ page_heading_key('industry_printed') }}
