-- Text slice C task C1: BLOCKS THE BUILD (severity error above 0; owner 2026-11-28, item 5). The older wording below about warning is superseded.
-- Text slice L final fix wave (2026-11-28, rulings 34 and 35): THE test of hard constraint N2 (every published position has an issuer),
-- on the one published basis, after corrections (int_name_corrected_constraint, N2_issuer_present_corrected: issuer from the page, the
-- label or a correction). It replaces the two page-basis tests (int_text_name_constraint_n2, int_text_name_issuer_every_position), which
-- could not see the 60 positions a correction made published with no printed row. Warns on any row and never fails the build (rulings 4,
-- 28 and 35: the owner decides whether it blocks); ceiling var name_hard_max.N2_issuer_present = 0, measured 0 of 63,785 on 2026-11-28
-- (scripts/text/q_lf_basis.sql). A pass says an issuer is there, not that it is right: 50 of the 63,785 are whole labels (an owner
-- question, int_name_corrected_finding). The constraint row's logic is shown to fail in the unit test
-- int_name_corrected_constraint_cases (models/intermediate/_name_correction.yml).
{{ config(severity='error', error_if='>' ~ var('name_hard_max')['N2_issuer_present']) }}
select accession, context_id, cik, report_date, reason
from {{ ref('int_name_corrected_constraint') }}
where constraint_name = 'N2_issuer_present_corrected' and result = 'fail'
