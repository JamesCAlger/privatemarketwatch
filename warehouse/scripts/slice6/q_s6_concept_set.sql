-- Slice 6 S6 (2026-12-14): the draft findings of the check "concept set changed against the prior quarter"
-- (int_concept_set_changed_finding_draft): fund, report date, prior date, concepts added and removed, positions and fair value (USD m)
-- of the fund-date. Read-only.
select cik, report_date, prior_report_date, concepts_added, concepts_removed, positions, round(fair_value_latest / 1e6, 1) as fv_musd
from int_concept_set_changed_finding_draft
order by cik, report_date
