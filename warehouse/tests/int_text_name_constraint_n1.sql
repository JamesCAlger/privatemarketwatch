-- A plain test since text slice L task L10 (it was baseline_int_text_name_constraint_n1): it runs in the CI fixture too.
-- Text slice L task L7, hard constraint N1 on the constraint table: the labels whose parts do not rebuild the label. Warns on any row
-- (controller ruling 4: it blocks nothing in this slice) and never fails the build (controller ruling 28: the owner decides whether it blocks; it warns above var name_hard_max.N1_label_rebuild)
-- (0, measured 2026-11-28, scripts/text/q_l7_constraint_by_fund.sql: 0 of 177,182 labels). The same query as the test
-- int_label_part_rebuild (macro label_part_rebuild_all). A rise is a part that drops text.
{{ config(severity='warn', warn_if='>' ~ var('name_hard_max')['N1_label_rebuild']) }}
{{ name_constraint_fails('N1_label_rebuild') }}
