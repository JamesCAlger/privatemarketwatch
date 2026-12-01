-- T7 fix round 1 (controller ruling 20), written BEFORE the trial is re-run: for every expected not_tied block of the
-- seeded cases, the members whose value read 1,000 times too large (difference = 0.999 * value) or too small (difference
-- = -999 * value) matches the expected difference within one printing unit, and which of those are not also an
-- equals_one_member match (the guard). Member values: the base corrected fair value, the changed one for a change case.
-- Read-only. Run from warehouse/.
with s as (select * from stg_totals_seeded_error)
, e as (select * from stg_totals_seeded_error_expected where expected_status = 'not_tied')
, blk as (
    select e.case_id, s.accession, c.row_index, c.printing_unit, e.expected_difference_units * c.printing_unit as d
    from e join s using (case_id) join int_block_check c on c.accession = s.accession and c.context_id = e.block_context_id
)
, pv as (
    select accession, context_id, cast(value as decimal(38, 10)) as fv
    from int_field_corrected where field = 'fair_value' and status in ('normalised', 'corrected')
)
select b.case_id, b.row_index, m.member_context_id
    , case when s.kind = 'change' and s.member_context_id = m.member_context_id then pv.fv * s.factor + s.delta else pv.fv end as v
    , b.d
    , abs(abs(v) - abs(b.d)) < b.printing_unit as also_equals_one_member
from blk b
join s using (case_id)
join int_block_member m on m.accession = b.accession and m.row_index = b.row_index and m.member_kind = 'position'
join pv on pv.accession = m.accession and pv.context_id = m.member_context_id
where abs(b.d - 0.999 * v) < b.printing_unit or abs(b.d + 999 * v) < b.printing_unit
order by 1, 2
