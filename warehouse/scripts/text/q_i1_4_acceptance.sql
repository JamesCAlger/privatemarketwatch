-- Slice I task I1, the acceptance count: published positions per fund by what the fund's industry_heading rule reads
-- (int_industry_heading_match.heading_reading), with not_industry split by kind. published is counted apart from the model;
-- sum_check is published minus the parts and must be 0. no_rule and several_rules are the acceptance failures (test
-- industry_heading_unmatched_fund_ceiling). Read only.
with pos as (
    select cik, count(*) as published from int_row_corrected where is_published group by 1
)
select p.cik, p.published
    , count(*) filter (where m.heading_reading = 'industry') as industry
    , count(*) filter (where m.not_industry_kind = 'commitments') as commitments
    , count(*) filter (where m.not_industry_kind = 'joint_venture') as joint_venture
    , count(*) filter (where m.not_industry_kind = 'structured_finance') as structured_finance
    , count(*) filter (where m.not_industry_kind = 'cash') as cash
    , count(*) filter (where m.not_industry_kind = 'section') as section
    , count(*) filter (where m.heading_reading = 'no_heading_at_level') as no_heading_at_level
    , count(*) filter (where m.heading_reading = 'no_rule') as no_rule
    , count(*) filter (where m.heading_reading = 'several_rules') as several_rules
    , count(distinct m.industry_text) as industry_texts
    , p.published - count(m.accession) as sum_check
from pos p
left join int_industry_heading_match m on m.cik = p.cik
group by p.cik, p.published
order by p.cik
