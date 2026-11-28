-- Text slice L task L7, hard constraint N3 on the constraint table: a page issuer that does not come from the position's own row or from a
-- row with facts above it in the same schedule. Warns on any row (controller ruling 4) and fails the build above var
-- name_hard_max.N3_page_part_source (0, measured 2026-11-28: 0 of 63,720 positions with a page issuer; 5 positions have none and are
-- not applicable). The same query as the test int_page_name_carry_source (macro page_name_carry_problems).
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('name_hard_max')['N3_page_part_source']) }}
{{ name_constraint_fails('N3_page_part_source') }}
