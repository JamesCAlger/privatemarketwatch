-- Slice 6 S10a (2026-12-14): the pending owner rule findings (int_owner_rule_pending_finding) per key and fund, with their size
-- (positions, the finding's own latest report date, fair value there and over all dates, USD m) and fields. Read-only.
select rule_key, cik, finding_id, array_to_string(fields, ';') as fields, positions, field_values
     , latest_report_date, round(fair_value_latest / 1e6, 1) as fv_latest_musd, round(fair_value_all / 1e6, 1) as fv_all_musd
from main.int_owner_rule_pending_finding
order by rule_key, cik
