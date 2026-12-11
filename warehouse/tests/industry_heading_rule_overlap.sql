-- Text slice I task I1: no two industry_heading rules of one fund are in force at the same time (both would decide the
-- industry level). Open dates are unbounded. Ceiling 0, error. The loader refuses the same case; this test checks the loaded
-- rows independently.
select a.cik, a.rule_id as rule_a, b.rule_id as rule_b, a.valid_from as from_a, a.valid_to as to_a, b.valid_from as from_b
    , b.valid_to as to_b
from {{ ref('int_industry_heading_rule') }} a
join {{ ref('int_industry_heading_rule') }} b on b.cik = a.cik and b.rule_id > a.rule_id
where coalesce(a.valid_from, date '0001-01-01') <= coalesce(b.valid_to, date '9999-12-31')
  and coalesce(b.valid_from, date '0001-01-01') <= coalesce(a.valid_to, date '9999-12-31')
