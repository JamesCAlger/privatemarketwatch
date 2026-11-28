-- Text slice L task L4, hard constraint N3: a carried issuer comes from a row that (a) is above the position's row, (b) is in
-- the same schedule, (c) has tagged facts (stg_filed_document_row.fact_count > 0, read from the filed layer, not from the
-- model's own cell table), and (d) exists (the row named by issuer_row). Also: an own issuer is read from the position's own
-- row. A heading row (no facts) never gives an issuer: problem (c). Severity warn (controller ruling 4: the constraints N1 to N3
-- do not block in this slice). Ceiling 0 after the four positions carried from a heading in the first measurement (listed in
-- q_l4_carry_heading.sql), which are refused, not carried: measured 0. Fix round 1 adds the total-row check (problem 5).
-- Text slice L task L7: the query is now the macro page_name_carry_problems (macros/name_constraint.sql), shared with the
-- constraint model int_text_name_constraint, so N3 is defined once.
-- Text slice L task L10: the ceiling is written as a number, the var of the same constraint (name_hard_max.N3_page_part_source, 0 and its
-- reason in dbt_project.yml), as in tests/int_text_name_constraint_n3.sql. The test warns above it and never fails (ruling 28).
{{ config(severity='warn', warn_if='>' ~ var('name_hard_max')['N3_page_part_source']) }}
{{ page_name_carry_problems() }}
