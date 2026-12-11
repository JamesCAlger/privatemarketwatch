-- Text slice I task I4, fix round 1: the fund_rename rows of int_industry_freshness next to the vocabulary-change dates that
-- baseline section 1 names. The dates and the section 1 figures in the values list are COPIED FROM BASELINE SECTION 1 (task I0,
-- q_i0_10 / q_i0_11 / q_i0_12), not computed here. on_named_date: the rename falls on a named date of its fund. A named date with no
-- rename gives one row with the rename columns null. Per rename row also the fund's renames and issuers on that date.
with named(cik, report_date, section1_change) as (
    values
        ('0001287750', date '2023-03-31', '"&" to "and": 11 texts renamed, 614 positions'),
        ('0001287750', date '2024-12-31', 'renamed list: 6 new and 7 gone, 305 positions'),
        ('0001803498', date '2024-09-30', '"Financial Services" replaces "Diversified Financial Services"'),
        ('0001838126', date '2025-12-31', 'non-GICS to GICS: 48 new texts and 31 gone, 736 positions')
)
, r as (
    select cik, report_date, industry_before, industry_after, issuers, issuers_carrying_before, positions_before, positions_after
    from main.int_industry_freshness
    where change_kind = 'fund_rename'
)
select coalesce(r.cik, n.cik) as cik
    , coalesce(r.report_date, n.report_date) as report_date
    , n.cik is not null as on_named_date
    , r.cik is not null as has_rename
    , n.section1_change
    , r.industry_before, r.industry_after, r.issuers, r.issuers_carrying_before, r.positions_before, r.positions_after
    , count(r.cik) over (partition by coalesce(r.cik, n.cik), coalesce(r.report_date, n.report_date)) as renames_on_date
    , sum(r.issuers) over (partition by coalesce(r.cik, n.cik), coalesce(r.report_date, n.report_date)) as issuers_on_date
    , sum(r.positions_before) over (partition by coalesce(r.cik, n.cik), coalesce(r.report_date, n.report_date)) as positions_before_on_date
    , sum(r.positions_after) over (partition by coalesce(r.cik, n.cik), coalesce(r.report_date, n.report_date)) as positions_after_on_date
from r
full outer join named n on n.cik = r.cik and n.report_date = r.report_date
order by 1, 2, r.industry_before
