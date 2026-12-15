-- Slice 6, before S7 (2026-12-15): the findings that entered the ledger with the S6 checks and the S5/S10 sources, per source and fund.
-- findings, rows (positions of ledger_finding_size; a fund-level check counts the positions its detail sizes), the fund's latest report
-- date with a published position, the findings that still have a row on that date and their fair value there (fair_value_latest of
-- those findings), and fair value over every date (USD m; a position in two findings of one source counts twice). Read-only.
with fund_latest as (
    select cik, max(report_date) as fund_latest_date from main.int_observation group by cik
)

, f as (
    select l."check", l.cik, s.positions, s.latest_report_date, s.fair_value_latest, s.fair_value_all, fl.fund_latest_date
    from main.ledger_finding l
    join main.ledger_finding_size s on s.finding_id = l.finding_id
    left join fund_latest fl on fl.cik = l.cik
    where l."check" in ('int_rate_bound_finding', 'int_page_tag_differs_finding', 'int_concept_set_changed_finding',
        'int_rate_legs_finding', 'int_negative_value_finding', 'int_value_ratio_finding', 'int_foreign_unit_finding',
        'int_equity_shares_finding', 'int_past_maturity_accruing_finding', 'int_unresolved_row_finding',
        'int_correction_not_applied_finding', 'int_status_tag_only_finding')
)

select "check", cik, count(*) as findings, sum(positions) as rows, any_value(fund_latest_date) as fund_latest_date
    , count(*) filter (where latest_report_date = fund_latest_date) as findings_on_latest
    , round(coalesce(sum(fair_value_latest) filter (where latest_report_date = fund_latest_date), 0) / 1e6, 1) as fv_latest_musd
    , round(sum(fair_value_all) / 1e6, 1) as fv_all_musd
from f
group by all
union all
select "check", '(all)', count(*), sum(positions), null, count(*) filter (where latest_report_date = fund_latest_date)
    , round(coalesce(sum(fair_value_latest) filter (where latest_report_date = fund_latest_date), 0) / 1e6, 1)
    , round(sum(fair_value_all) / 1e6, 1)
from f
group by all
order by 1, 2
