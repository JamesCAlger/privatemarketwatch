-- A plain test since text slice L task L10 (it was baseline_int_text_name_constraint_n3): it runs in the CI fixture too.
-- Text slice C task C1: BLOCKS THE BUILD (severity error above 0; owner 2026-11-28, item 5). The older wording below about warning is superseded.
-- Text slice L task L7, hard constraint N3 on the constraint table: a page issuer that does not come from the position's own row or from a
-- row with facts above it in the same schedule, or a page instrument not found in a cell of the position's own row. THE test of N3 since
-- the final fix wave (ruling 35; the duplicate int_page_name_carry_source is removed). Warns on any row and never fails the build (rulings
-- 4, 28 and 35; the owner decides whether it blocks; it warns above var name_hard_max.N3_page_part_source = 0).
-- Measured 2026-11-28 (final review f1_spot.sql, scripts/text/q_lf_counts.sql): 63,724 positions pass and 1 is not applicable (no page issuer
-- and no page instrument; its issuer is the label's), of 63,725 positions with a printed row. The instrument part checks 41,831 page
-- instruments, 0 not found: 39,723 read from their own column must EQUAL a cell of the own row; 2,108 cut from the issuer cell need only be
-- CONTAINED in one, which is true by construction (ruling 29b; macro name_instrument_in_row, cases in int_text_name_constraint_cases).
{{ config(severity='error', error_if='>' ~ var('name_hard_max')['N3_page_part_source']) }}
{{ name_constraint_fails('N3_page_part_source') }}
