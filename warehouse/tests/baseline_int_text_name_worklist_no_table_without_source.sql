-- Text slice L task L6: a table signature with published positions and no label_source rule (unit kind table_no_label_source). Measured 0 on
-- 2026-11-28. Ceiling 0, and the reason is a gap in this task, not a tolerance: a label_source proposal (a column assignment for a new table
-- signature) has no bundle yet, so a nonzero count would be units nobody can send to the agent. The first row here is the cue to build
-- that bundle (and its verdict) before a run. A baseline test (not run in the CI fixture, whose invented funds have no label_source rule).
select unit_key, cik, key_a as table_signature, rows_in_unit
from {{ ref('int_text_name_worklist') }}
where unit_kind = 'table_no_label_source'
