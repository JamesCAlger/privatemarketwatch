-- Slice 6 close (2026-12-15): the pending owner rules today, per rule and fund, with size and one example. Read-only.
select rule_key, cik, positions, latest_report_date, round(fair_value_latest / 1e6, 1) as fv_latest_m, round(fair_value_all / 1e6, 1) as fv_all_m
     , left(example, 170) as example
from main.int_owner_rule_pending_finding
order by rule_key, cik
