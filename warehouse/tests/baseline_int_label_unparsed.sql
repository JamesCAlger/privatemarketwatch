-- Text slice L task L3: published labels a fund rule covers by date and that could not be read (outcome unparsed). Listed
-- here, not dropped: each is read as the whole label an issuer (default rule), graded untested, and goes to task L6.
-- Ceiling baseline_max.int_label_unparsed (total) and per fund in tests/int_label_unparsed_fund_ceiling.sql; measured
-- 2026-11-27 in docs/baseline_text_label_2026-11-27.md section 3 (scripts/text/q_l3_outcome_fund.sql).
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_label_unparsed']) }}
select cik, accession, context_id, report_date, unparsed_reason
from {{ ref('int_label_outcome') }}
where outcome = 'unparsed' and is_published
