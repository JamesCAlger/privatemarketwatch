-- Totals slice T4 baseline: heading rows that carry facts (int_page_heading.heading_with_facts, defect 2). Ceiling
-- baseline_max.int_page_heading_with_facts, the value measured 2026-11-30 (scripts/totals/q_t4_7_heading_counts.sql). A
-- rise is a new label row with aggregate or nil facts above a position: look at it. Warns while above 0.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_page_heading_with_facts'])) }}
select accession, cik, report_date, schedule_seq, row_index, text
from {{ ref('int_page_heading') }}
where heading_with_facts
