-- Totals slice T4 baseline: printed total rows that close no heading (int_page_heading_close, close_by close_unmatched): no
-- heading matches the label, the row does not total the schedule, and its innermost kind has no level in its schedule.
-- Ceiling baseline_max.int_page_heading_close_unmatched, the value measured 2026-11-30 (scripts/totals/q_t4_6_close_counts.sql;
-- reasons in dbt_project.yml). Warns while above 0, fails above the ceiling.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_page_heading_close_unmatched']) }}
select accession, cik, report_date, schedule_seq, row_index, innermost_kind, printed_label
from {{ ref('int_page_heading_close') }}
where close_by = 'close_unmatched'
