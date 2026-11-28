-- A baseline test: the invented CI fixture funds break the ceiling (one fixture position has no issuer), the five funds do not.
-- Text slice L task L7, hard constraint N2 on the constraint table: published positions with no issuer from the page or the label.
-- Warns on any row (controller ruling 4) and never fails the build (controller ruling 28: the owner decides whether it blocks; it warns above var name_hard_max.N2_issuer_present) (0, measured 2026-11-28:
-- 0 of 63,725 positions; 5 have no page issuer and take the label's). The same condition as the test int_text_name_issuer_every_position.
{{ config(severity='warn', warn_if='>' ~ var('name_hard_max')['N2_issuer_present']) }}
{{ name_constraint_fails('N2_issuer_present') }}
