-- Baseline: a fund-quarter that has financials should have positions.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['fund_quarter_without_positions'])) }}
select cik, report_date, net_assets, investments_at_fair_value_filed
from {{ ref('fact_fund_period') }}
where not has_positions
