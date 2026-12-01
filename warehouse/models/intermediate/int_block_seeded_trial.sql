-- Totals slice T7 (2026-11-30): proof of power by seeded errors. Each seeded case (stg_totals_seeded_error) is applied
-- ALONE to a copy of its filing's membership and position values, never to the real models, and the copy is checked by
-- the macro block_check: the same sums, statuses and hints as int_block_check. One row per (case, block) for every
-- block the case was expected to affect (stg_totals_seeded_error_expected, written before the trial was run) and every
-- block whose result the case changed against int_block_check; as_expected says whether the two agree.
--
-- What each kind does to the copy (the case names its block by the total row's context id):
--   drop       the member's membership row of the named block is removed (that block only)
--   duplicate  the member's membership row of the named block is added once more (that block only)
--   move       the member's membership row leaves the named block and joins the target block (target_context_id); the
--              two blocks only
--   change     the position's counted fair value becomes value * factor + delta in the copy of the values; every block
--              that holds the position sees it, and so do the printed rows the hints compare with
-- Drop, duplicate and move are membership errors of one block (the layout put a row in or out of a block); change is a
-- value error of the position. Nothing else of the filing changes.
--
-- Columns
--   case_resolved  the case names one block by its context id, the block's key equals the case's block_key, the member
--                  is a position member of it, and for a move the target is one block of the same schedule, its key
--                  equals target_block_key and it does not hold the member already; for a change the position has a
--                  counted fair value
--   in_expected    the row is one the expectation file lists; a changed block it does not list is a row with
--                  in_expected false and as_expected false (the case spilled beyond what was expected)
--   as_expected    case_resolved, in_expected, and the actual status, difference in printing units (within 1e-6) and
--                  hints (as sorted lists; none for a tie) equal the expected ones
--   *_finding_kind the block finding the status gives (int_block_finding: block_<status> for not_tied, partial, empty)
with seeded as (
    select * from {{ ref('stg_totals_seeded_error') }}
)

, expected as (
    select * from {{ ref('stg_totals_seeded_error_expected') }}
)

, blocks as (
    select b.* from {{ ref('int_block') }} b
    semi join seeded s on s.accession = b.accession
)

, scenarios as (
    select case_id as scenario_id, accession from seeded
)

, base_member as (
    select m.accession, m.row_index, m.schedule_seq, m.member_kind, m.member_context_id, m.member_row_index
        , m.member_schedule_seq, m.is_published
    from {{ ref('int_block_member') }} m
    semi join seeded s on s.accession = m.accession
)

, base_value as (
    select v.accession, v.context_id, cast(v.value as decimal(38, 10)) as fv
    from {{ ref('int_field_corrected') }} v
    semi join seeded s on s.accession = v.accession
    where v.field = 'fair_value' and v.status in ('normalised', 'corrected')
)

-- the block and the target the case names, by the total row's context id
, case_block as (
    select
        s.*
        , (select count(*) from blocks b where b.accession = s.accession and b.context_id = s.block_context_id) as block_rows
        , (select count(*) from blocks b where b.accession = s.accession and b.context_id = s.target_context_id)
            as target_rows
        , b.row_index as block_row_index
        , b.schedule_seq as block_schedule_seq
        , b.block_key as found_block_key
        , t.row_index as target_row_index
        , t.schedule_seq as target_schedule_seq
        , t.block_key as found_target_key
    from seeded s
    left join blocks b on b.accession = s.accession and b.context_id = s.block_context_id
    left join blocks t on t.accession = s.accession and t.context_id = s.target_context_id
    qualify row_number() over (partition by s.case_id order by b.row_index, t.row_index) = 1
)

-- the membership row the case acts on
, hit as (
    select c.case_id, m.*
    from case_block c
    join base_member m
        on m.accession = c.accession and m.row_index = c.block_row_index and m.member_kind = 'position'
        and m.member_context_id = c.member_context_id
)

, resolved as (
    select
        c.*
        , (select count(*) from hit h where h.case_id = c.case_id) as member_rows
        , exists (select 1 from base_member m where m.accession = c.accession and m.row_index = c.target_row_index
                  and m.member_context_id = c.member_context_id) as target_holds_member
        , exists (select 1 from base_value v where v.accession = c.accession and v.context_id = c.member_context_id)
            as member_has_value
    from case_block c
)

, case_ok as (
    select
        *
        , kind in ('drop', 'duplicate', 'change', 'move')
          and block_rows = 1 and found_block_key = block_key and member_rows = 1
          and (kind <> 'move' or (target_rows = 1 and found_target_key = target_block_key
                                  and target_schedule_seq = block_schedule_seq and not target_holds_member))
          and (kind <> 'change' or (member_has_value and (factor <> 1 or delta <> 0)))
            as case_resolved
    from resolved
)

, members as (
    -- the filing's membership, untouched except the case's own row for a drop or a move
    select c.case_id as scenario_id, m.*
    from case_ok c
    join base_member m on m.accession = c.accession
    where not (c.kind in ('drop', 'move') and m.row_index = c.block_row_index and m.member_kind = 'position'
               and m.member_context_id = c.member_context_id)
    union all by name
    -- duplicate: the member once more in its block
    select h.case_id as scenario_id, h.* exclude (case_id)
    from hit h join case_ok c on c.case_id = h.case_id
    where c.kind = 'duplicate'
    union all by name
    -- move: the member in the target block
    select h.case_id as scenario_id, h.* exclude (case_id, row_index, schedule_seq)
        , c.target_row_index as row_index, c.target_schedule_seq as schedule_seq
    from hit h join case_ok c on c.case_id = h.case_id
    where c.kind = 'move' and c.target_row_index is not null
)

, position_values as (
    select
        c.case_id as scenario_id
        , v.accession
        , v.context_id
        , case when c.kind = 'change' and v.context_id = c.member_context_id then v.fv * c.factor + c.delta else v.fv end
            as fv
    from case_ok c
    join base_value v on v.accession = c.accession
)

, trial as (
    {{ block_check('blocks', 'scenarios', 'members', 'position_values') }}
)

, base as (
    select c.* from {{ ref('int_block_check') }} c
    semi join seeded s on s.accession = c.accession
)

, compared as (
    select
        t.scenario_id as case_id
        , t.*
        , b.status as base_status
        , b.difference_units as base_difference_units
        , t.status is distinct from b.status or t.difference is distinct from b.difference
            or t.hints is distinct from b.hints as changed
    from trial t
    left join base b on b.accession = t.accession and b.row_index = t.row_index
)

, exp_row as (
    select e.*, s.accession, b.row_index
    from expected e
    left join seeded s on s.case_id = e.case_id
    left join blocks b on b.accession = s.accession and b.context_id = e.block_context_id
)

, selected as (
    select c.*
    from compared c
    where c.changed or exists (select 1 from exp_row e where e.case_id = c.case_id and e.row_index = c.row_index)
)

, joined as (
    select
        coalesce(e.case_id, a.case_id) as case_id
        , coalesce(e.block_context_id, a.context_id) as block_context_id
        , e.case_id is not null as in_expected
        , e.expected_status
        , e.expected_difference_units
        , e.expected_hints
        , e.note as expected_note
        , a.* exclude (case_id)
    from exp_row e
    full join selected a on a.case_id = e.case_id and a.row_index = e.row_index
)

select
    j.case_id
    , c.kind
    , c.cik
    , c.accession
    , j.report_date
    , j.filing_role
    , c.member_context_id
    , c.block_context_id as case_block_context_id
    , c.target_context_id as case_target_context_id
    , j.block_context_id
    , j.row_index
    , j.block_id
    , j.block_key
    , j.level
    , j.printed_label
    , c.factor
    , c.delta
    , coalesce(c.case_resolved, false) as case_resolved
    , j.in_expected
    , j.expected_status
    , j.status as actual_status
    , j.expected_difference_units
    , j.difference_units as actual_difference_units
    , j.expected_hints
    , case when j.hints is not null then list_sort(j.hints) end as actual_hints
    , j.hint_rows as actual_hint_rows
    , case when j.expected_status in ('not_tied', 'partial', 'empty') then 'block_' || j.expected_status end
        as expected_finding_kind
    , case when j.status in ('not_tied', 'partial', 'empty') then 'block_' || j.status end as actual_finding_kind
    , j.base_status
    , j.base_difference_units
    , j.filed_value
    , j.our_sum
    , j.difference
    , j.printing_unit
    , j.member_count
    , coalesce(c.case_resolved, false) and j.in_expected and j.status is not null
        and j.status = j.expected_status
        and abs(coalesce(j.difference_units, 0) - coalesce(j.expected_difference_units, 0)) < 1e-6
        and coalesce(list_sort(j.hints), []::varchar[]) = coalesce(j.expected_hints, []::varchar[])
        as as_expected
    , j.expected_note
    , c.note as case_note
from joined j
left join case_ok c on c.case_id = j.case_id
