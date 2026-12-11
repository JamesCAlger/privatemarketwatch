-- Text slice I task I1: no two industry_member rules of one fund and member are in force at the same time (each says which
-- industry the member names). Open dates are unbounded. Ceiling 0, error. The loader refuses the same case; this test checks
-- the loaded rows independently.
select a.cik, a.member, a.rule_id as rule_a, b.rule_id as rule_b
from {{ ref('int_industry_member_rule') }} a
join {{ ref('int_industry_member_rule') }} b on b.cik = a.cik and b.member = a.member and b.rule_id > a.rule_id
where coalesce(a.valid_from, date '0001-01-01') <= coalesce(b.valid_to, date '9999-12-31')
  and coalesce(b.valid_from, date '0001-01-01') <= coalesce(a.valid_to, date '9999-12-31')
