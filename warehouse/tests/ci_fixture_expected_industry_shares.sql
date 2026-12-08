-- CI fixture only (warehouse/ci/README.md; enabled by --vars ci_fixture: true). Text slice I task I8: the industry shares per
-- fund on the fixture, as absolute fair value (share times fair_value_abs). Fund 1 (26 positions, 3,270): printed and filled
-- 1,340 (task I9: 1,430 less the three cash positions, 50 + 30 + 10, now under a not_industry heading), checked 360 all by the
-- member_string route (final fix wave 2026-12-08: the members name the industry too; label route before), text sector 300, company
-- sector 210. Fund 2 (1 position, 300): nothing. Fund 3 (3 positions, 450): printed and
-- filled 450, none checked (task I9: its tied block names another industry), no sector. Returns every fund-period that differs.
{{ config(enabled=var('ci_fixture', false)) }}
with expected as (
    select * from (values
          ('0000000001', 3270, 1340, 1340, 360, 0, 360, 0, 300, 210)
        , ('0000000002', 300, 0, 0, 0, 0, 0, 0, 0, 0)
        , ('0000000003', 450, 450, 450, 0, 0, 0, 0, 0, 0)
    ) t(cik, den, printed, filled, checked, label, member_string, member_rule, text_sector, company_sector)
)

, actual as (
    select cik, fair_value_abs as den
        , industry_share_printed * fair_value_abs as printed
        , industry_share_filled * fair_value_abs as filled
        , industry_share_checked * fair_value_abs as checked
        , industry_share_checked_label * fair_value_abs as label
        , industry_share_checked_member_string * fair_value_abs as member_string
        , industry_share_checked_member_rule * fair_value_abs as member_rule
        , industry_share_text_sector * fair_value_abs as text_sector
        , industry_share_company_sector * fair_value_abs as company_sector
    from {{ ref('int_industry_fund_period_share') }}
    where report_date = '2026-03-31'
)

select coalesce(e.cik, a.cik) as cik, 'industry shares differ or missing' as problem
from expected e
full join actual a on a.cik = e.cik
where e.cik is null or a.cik is null
   or abs(a.den - e.den) > 1e-6 or abs(a.printed - e.printed) > 1e-6 or abs(a.filled - e.filled) > 1e-6
   or abs(a.checked - e.checked) > 1e-6 or abs(a.label - e.label) > 1e-6 or abs(a.member_string - e.member_string) > 1e-6
   or abs(a.member_rule - e.member_rule) > 1e-6 or abs(a.text_sector - e.text_sector) > 1e-6
   or abs(a.company_sector - e.company_sector) > 1e-6
   or (select count(*) from {{ ref('int_industry_fund_period_share') }}) <> 3
