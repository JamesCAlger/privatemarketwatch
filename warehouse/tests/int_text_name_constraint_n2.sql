-- A plain test since text slice L task L10 (it was baseline_int_text_name_constraint_n2): the invented CI fixture used to break it with one
-- position that had no issuer (c-10, an operating account with no label); the fixture's first fund now has a page rule for its
-- schedule, which reads that position's issuer from the printed row, so the ceiling holds and the test runs in CI too.
-- Text slice L task L7, hard constraint N2 on the constraint table: published positions with no issuer from the page or the label.
-- Warns on any row (controller ruling 4) and never fails the build (controller ruling 28: the owner decides whether it blocks; it warns above var name_hard_max.N2_issuer_present) (0, measured 2026-11-28:
-- 0 of 63,725 positions; 5 have no page issuer and take the label's). The same condition as the test int_text_name_issuer_every_position.
{{ config(severity='warn', warn_if='>' ~ var('name_hard_max')['N2_issuer_present']) }}
{{ name_constraint_fails('N2_issuer_present') }}
