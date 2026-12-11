-- Text slice I task I5: no two industry_gics rules of one fund and text key are in force at the same time (both would map the
-- text). Open dates are unbounded. Ceiling 0, error. The loader refuses the same case; this test checks the loaded rows.
select a.cik, a.industry_key, a.rule_id as rule_a, b.rule_id as rule_b, a.valid_from as from_a, a.valid_to as to_a
    , b.valid_from as from_b, b.valid_to as to_b
from {{ ref('int_industry_gics_rule') }} a
join {{ ref('int_industry_gics_rule') }} b on b.cik = a.cik and b.industry_key = a.industry_key and b.rule_id > a.rule_id
where coalesce(a.valid_from, date '0001-01-01') <= coalesce(b.valid_to, date '9999-12-31')
  and coalesce(b.valid_from, date '0001-01-01') <= coalesce(a.valid_to, date '9999-12-31')
