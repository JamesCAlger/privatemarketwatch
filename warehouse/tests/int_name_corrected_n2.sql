-- Text slice L final fix wave (2026-11-28, rulings 34 and 35): THE test of hard constraint N2 (every published position has an issuer),
-- on the one published basis, after corrections (int_name_corrected_constraint, N2_issuer_present_corrected: issuer from the page, the
-- label or a correction). It replaces the two page-basis tests (int_text_name_constraint_n2, int_text_name_issuer_every_position), which
-- could not see the 60 positions a correction made published with no printed row. Since text slice C task C1 it BLOCKS THE BUILD: severity
-- error above var name_hard_max.N2_issuer_present = 0 (owner 2026-11-28, item 5), measured 0 of 63,785 (scripts/text/q_lf_basis.sql,
-- scripts/text/q_c1_counts.sql). A pass says an issuer is there, not that it is right: 50 of the 63,785 were whole labels (an owner
-- question, int_name_corrected_finding). The constraint row's logic is shown to fail in the unit test
-- int_name_corrected_constraint_cases (models/intermediate/checks/_name_correction.yml).
{{ config(severity='error', error_if='>' ~ var('name_hard_max')['N2_issuer_present']) }}
select accession, context_id, cik, report_date, reason
from {{ ref('int_name_corrected_constraint') }}
where constraint_name = 'N2_issuer_present_corrected' and result = 'fail'
