-- A plain test since text slice L task L10 (it was baseline_int_text_name_constraint_n3): it runs in the CI fixture too.
-- Text slice L task L7, hard constraint N3 on the constraint table: a page issuer that does not come from the position's own row or from a
-- row with facts above it in the same schedule. Warns on any row (controller ruling 4) and never fails the build (ruling 28; the owner decides whether it blocks; it warns above var
-- name_hard_max.N3_page_part_source (0, measured 2026-11-28: 0 of 63,720 positions with a page issuer; 5 positions have none and are
-- not applicable). The same query as the test int_page_name_carry_source (macro page_name_carry_problems).
{{ config(severity='warn', warn_if='>' ~ var('name_hard_max')['N3_page_part_source']) }}
{{ name_constraint_fails('N3_page_part_source') }}
