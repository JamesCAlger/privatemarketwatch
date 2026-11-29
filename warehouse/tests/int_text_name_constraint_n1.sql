-- A plain test since text slice L task L10 (it was baseline_int_text_name_constraint_n1): it runs in the CI fixture too.
-- Text slice C task C1: BLOCKS THE BUILD (severity error above 0; owner 2026-11-28, item 5, 'they may block from the next slice'). The older wording below about warning is superseded.
-- Text slice L task L7, hard constraint N1 on the constraint table: the labels whose parts do not rebuild the label. THE test of N1 since the
-- final fix wave (ruling 35: one test per hard constraint; the duplicate int_label_part_rebuild, which errored above 0, is removed). Warns
-- on any row and never fails the build (rulings 4, 28 and 35: the owner decides whether it blocks; it warns above var
-- name_hard_max.N1_label_rebuild = 0). Measured 0 of 177,182 labels on 2026-11-28 (scripts/text/q_l7_constraint_by_fund.sql).
-- PLAINLY: the rebuild is true by construction; the one part that can fail is the gap check (a part that drops characters leaves them in a
-- gap that then holds more than separators). The case test int_label_part_rebuild_cases shows that check failing on invented parts.
-- A rise is a part that drops text.
{{ config(severity='error', error_if='>' ~ var('name_hard_max')['N1_label_rebuild']) }}
{{ name_constraint_fails('N1_label_rebuild') }}
