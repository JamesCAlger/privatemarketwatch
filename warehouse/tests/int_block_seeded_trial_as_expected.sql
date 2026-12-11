-- Totals slice T7 (2026-11-30). Error, ceiling 0: every seeded error gives exactly its expected result. Returns
-- (a) every trial row that is not as_expected (a case that did not resolve, a block whose status, difference in printing
-- units or hints differ from the expectation, or a block the case changed that the expectation does not list), (b) every
-- seeded case with no trial row, and (c) every expected row whose case is not seeded. A case that fails is a finding
-- about the CHECK: the expectation is not changed to pass (task T7 brief).
select case_id, block_context_id, 'not as expected' as problem
from {{ ref('int_block_seeded_trial') }}
where as_expected is distinct from true
union all
select s.case_id, s.block_context_id, 'case has no trial row'
from {{ ref('stg_totals_seeded_error') }} s
anti join {{ ref('int_block_seeded_trial') }} t on t.case_id = s.case_id
union all
select e.case_id, e.block_context_id, 'expected row of a case not seeded'
from {{ ref('stg_totals_seeded_error_expected') }} e
anti join {{ ref('stg_totals_seeded_error') }} s on s.case_id = e.case_id
