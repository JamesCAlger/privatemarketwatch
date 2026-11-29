-- Text slice L final fix wave (2026-11-28, ruling 34): positions a correction made published, with no printed row, whose issuer is the whole
-- label (int_name_corrected reason no_page_row_whole_label; the label is unparsed because the head cut has no printed headings). Listed here,
-- not dropped and not hidden: the value stays (owner 2026-11-26: an untested reading is preferred to a missing one), graded untested, and
-- is an owner question (publish the whole label, or leave the name empty until that fund's rule reads the label). Warns while above zero;
-- fails above baseline_max.int_name_corrected_whole_label_no_page_row (50, measured 2026-11-28: one fund, 28 labels, 2023-03-31 to
-- 2026-06-30; scripts/text/q_lf_basis.sql). L11 part B (2026-11-29): the 50 have a printed row found after corrections and a page issuer: 50 -> 0;
-- the reason after_corrections_whole_label (a row found after corrections that gives no issuer) is counted here too.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_name_corrected_whole_label_no_page_row']) }}
select cik, accession, context_id, report_date, label_unparsed_reason, value
from {{ ref('int_name_corrected') }}
where field = 'issuer' and reason in ('no_page_row_whole_label', 'after_corrections_whole_label')
