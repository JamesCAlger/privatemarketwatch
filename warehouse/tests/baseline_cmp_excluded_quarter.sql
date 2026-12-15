-- Baseline (owner, 2026-11-19): fund-quarters left out of the comparison because production has no rows for them,
-- with the rows left out. Should fall to 0 when production is built with those filings.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['cmp_excluded_quarter'])) }}
select cik, report_date, accessions, published_rows, unpublished_rows
from {{ ref('cmp_excluded_quarter') }}
