-- Text slice I task I9 (2026-12-07): the measured counts behind the ceiling vars the slice added or moved, per fund, on the
-- current build, to compare with dbt_project.yml by eye (the error-above tests do not fail when a count FALLS below its ceiling).
-- Columns: unmatched (industry_heading_unmatched_max), text_missing, filled_missing, gics_unmapped, no_cache_entry,
-- freshness_moved, shares_outside (fact_fund_period_industry_shares_outside_max), no_membership and layout_findings
-- (block_no_membership_max, block_layout_findings_max; the slice moved HPS's), corr_reproduced, corr_held
-- (industry_correction_outcome_max). cmp_industry_max is checked by baseline_cmp_industry_moved (warns on any change). Read-only.
with r as (select * from main.int_industry_read)
, m as (select * from main.int_industry_heading_match)
, g as (select * from main.int_industry_gics)
, c as (select * from main.int_industry_company_gics)
, f as (select cik, count(*) as n from main.int_industry_freshness where change_kind = 'issuer_moved' group by cik)
, o as (select s.cik, count(*) as n from main.int_industry_fund_period_share s
        anti join main.fact_fund_period ff on ff.cik = s.cik and ff.report_date = s.report_date
        where s.fair_value_abs <> 0 group by s.cik)
, b as (select cik, count(*) filter (where status = 'no_membership') as no_membership from main.int_block_check group by cik)
, lf as (select cik, count(*) as n from main.int_block_finding where finding_kind = 'layout_not_described' group by cik)
, corr as (select a.cik
              , count(*) filter (where a.outcome_key = 'no_op|reproduced_by_read') as reproduced
              , count(*) filter (where a.outcome_key = 'no_op|held_for_owner') as held
           from main.int_correction_industry a group by a.cik)
select r.cik
    , (select count(*) from m where m.cik = r.cik and m.heading_reading in ('no_rule', 'several_rules')) as unmatched
    , count(*) filter (where r.industry_text is null) as text_missing
    , count(*) filter (where r.industry_filled is null) as filled_missing
    , (select count(*) from g where g.cik = r.cik and g.gics_status = 'unmapped') as gics_unmapped
    , (select count(*) from c where c.cik = r.cik and c.company_status = 'no_cache_entry') as no_cache_entry
    , coalesce(any_value(f.n), 0) as freshness_moved
    , coalesce(any_value(o.n), 0) as shares_outside
    , coalesce(any_value(b.no_membership), 0) as no_membership
    , coalesce(any_value(lf.n), 0) as layout_findings
    , coalesce(any_value(corr.reproduced), 0) as corr_reproduced
    , coalesce(any_value(corr.held), 0) as corr_held
from r
left join f on f.cik = r.cik
left join o on o.cik = r.cik
left join b on b.cik = r.cik
left join lf on lf.cik = r.cik
left join corr on corr.cik = r.cik
group by r.cik
order by r.cik
