-- Text slice L task L5, hard constraint N2: every published position has an issuer from some source. Severity warn (controller
-- ruling 4: N1 to N3 do not block in this slice). Ceiling 0 with no listed exceptions: a position with neither a page issuer
-- nor a label issuer is listed here. Measured 0.
-- Text slice L task L10: the ceiling is written as a number, the var of the same constraint (name_hard_max.N2_issuer_present, 0 and its
-- reason in dbt_project.yml), as in tests/int_text_name_constraint_n2.sql. The test warns above it and never fails (ruling 28).
{{ config(severity='warn', warn_if='>' ~ var('name_hard_max')['N2_issuer_present']) }}
select p.accession, p.context_id, 'published position has no issuer from either source' as problem
from {{ ref('int_page_name_cell') }} p
anti join {{ ref('int_text_name_read') }} r
    on r.accession = p.accession and r.context_id = p.context_id and r.part = 'issuer' and r.value is not null
