-- Text slice C task C4 (2026-11-29): the class values held beside the field, never written into it. One row per held value: (accession,
-- context_id, field, constraint_name, held_source, held_value, held_rule_id). From int_text_class_read.held (published positions, read side).
-- Constraints:
--   cell_differs_from_heading  heading and cell state different values for a field, outside one family (category: neither the parent of the
--                              other). category and lien: the heading's value is published, the cell's held. instrument_type: the cell's is
--                              published, the heading's held
--   heading_conflict           a farther class heading states a different value for the field than the nearest one that states it (category:
--                              neither the parent of the other); the nearest leads, the farther value is held
--   lien_without_debt          a page source states a lien and the published category takes none (class_category.takes_lien) or there is
--                              no category: no lien is published; each stated lien is held
--   label_differs              the label's instrument part states a value for a field the page publishes, and it differs (a label value that
--                              is the parent or a child of the page value is not a difference); the page value stands
--   cash_text_differs          a cash row (the row's cash flag) whose text gives a category other than cash: the text's category is published,
--                              the role's cash is held
-- value, source, rule_id: the published value of the field and its rule (null for lien_without_debt: nothing is published).
-- against_rule_key: the key of the rule the held value stands against (the published value's rule; for lien_without_debt the category's rule,
-- 'none' where there is no category; for heading_conflict the nearest heading's rule); held_rule_key: the held value's rule key ('role' for
-- the cash flag). int_text_class_finding groups by the two keys. Every held row is in exactly one finding.
-- A difference between two texts the same filer typed is a finding, not proof that either is wrong.
select
    r.accession
    , r.context_id
    , r.cik
    , r.report_date
    , r.field
    , h.constraint_name
    , h.held_value
    , h.held_source
    , h.held_rule_id
    , h.held_rule_key
    , h.against_rule_key
    , r.value
    , r.source
    , r.rule_id
    , r.status
from {{ ref('int_text_class_read') }} r
cross join unnest(r.held) as u(h)
where r.is_published
