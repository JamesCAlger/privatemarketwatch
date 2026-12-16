-- Totals slice T6 (2026-11-30): the block reconciliation. One row per int_block row (a printed total row of status
-- aggregate whose aggregate is not a twin): the printed total, the sum of the block's members, the difference in
-- printing units, a status and computed hints. Tolerance 0 printing units (owner, 2026-11-30). Nothing is corrected from
-- a total and no difference is plugged: a block that does not tie is a finding (int_block_finding).
--
-- BASIS: PRINTED. The members are int_block_member's: the printed position rows after corrections, published or not
-- (T5 ruling 1), and printed lines. An unpublished printed position (in the filings read, the joint venture schedules'
-- positions) counts its corrected fair value like a published one; members_unpublished and unpublished_sum show how much
-- of our_sum they are. The published basis is task T10's.
--
-- filed_value   the printed total's fair value (int_block.printed_fair_value, the context's first placed fact, as filed)
-- our_sum       the members' fair value after corrections: a position counts int_field_corrected fair_value when its
--               status is normalised or corrected, otherwise nothing (members_without_value counts those); a printed
--               line counts the line row's printed fair value. Summed as decimal(38, 10), so the sum is exact and does
--               not depend on the order of summing. Null unless the status is ties, not_tied, partial or empty.
-- difference    our_sum minus filed_value
-- printing_unit the unit the total is printed in: 10^scale times 10^-(digits after the decimal point) of the total's
--               displayed fair-value fact (the largest over its placements on the row), as T5's acceptance query derives it
-- status        line_item (a printed line, never tied or not tied); no_membership (nothing decided the block: one finding
--               per fund and layout); empty (an opening was decided but there is no member, or no member carries a
--               counted value; a finding); partial (fix round 1: some members carry a counted value and some do not, so
--               the block can neither tie nor miss; a finding); ties (every member counted, difference exactly 0);
--               not_tied (every member counted, difference not 0: a finding). None empty or partial today.
-- hints         not_tied rows only; computed, never judged; a list, several may apply, ['none'] when none does:
--   equals_one_member     |difference| equals one member's |value| (position or line), within less than one printing unit
--   equals_adjacent_row   |difference| equals the |value| of a printed row next to the block that is not a member: in the
--                         block's schedule, the nearest printed position row and the nearest printed total row above the
--                         block's first member (above the total row when no member sits in its schedule), and the nearest
--                         of each below the total row; within less than one printing unit
--   equals_row_in_block   (fix round 1, controller ruling 18) |difference| equals the |value| of a printed row INSIDE the
--                         block's span (after its first member row in the schedule, before the total row) that is not a
--                         member: a printed position row or a printed total row; within less than one printing unit
--   neighbour_offsets     another not_tied block of the same level in the same schedule of the filing has the opposite
--                         difference (the two differences add to less than one printing unit)
--   multiple_of_1000      difference_units is a whole, non-zero multiple of 1,000 (a round difference; T7 showed a real
--                         factor-1,000 slip on a value not a whole thousand of units does not carry it)
--   scale_slip_1000       (T7 fix round 1, controller ruling 20) a member, as read, explains the difference as a factor-
--                         1,000 slip: difference = 0.999 * value (read 1,000 times too large) or -999 * value (read 1,000
--                         times too small), within less than one printing unit; not a member equals_one_member names
--   rounding_1_2_units    |difference_units| is at most 2 (a hint, not a tolerance: the block is still not_tied)
-- hint_rows     what each hint matched: 'member <context>', 'above|below position <context> row <n>', 'above|below
--               total row <n>', 'inside position <context> row <n>', 'inside total row <n>', 'block row <n>' (the neighbour)
--               (fix round 1) 'scale member <context>'
-- filing_role   fitted, seen or holdout (stg_totals_holdout, the T0 record); 'unlisted' for a filing not in it
--
-- Block identity (fix round 1, controller ruling 19), for the finding id; it must survive a re-filed quarter, so it holds
-- no accession, no row and no table ordinal:
--   schedule_identity       which schedule of the filing the block is in, by what it holds, not by its ordinal:
--     'entity:<members>'    every printed position of the schedule carries the same entity member (seed aggregate_axis,
--                           entity_axis; a JV's or subsidiary's own schedule)                       (from entity_positions)
--     'fund'                otherwise, the schedule prints a published position (the fund's own schedule)   (from fund)
--     'entity:<members>'    otherwise, the schedule's positions carry one entity member set     (from entity_some_positions)
--     'entity:<members>'    otherwise, the block's own context carries an entity member              (from entity_block)
--     'schedule:<seq>'      otherwise the ordinal (a fallback that does not survive a reordering)    (from schedule_seq)
--   id_label_key            the printed label's key (int_block label_key), only when two blocks of one filing share
--                           (schedule_identity, block_key) (one aggregate context printed under two labels); else null.
--                           Counted within the filing, so the same block in an original and a re-filed filing keeps one id.
--                           A label reworded in a re-filing then gives a new id.
--   block_id                first 16 hex characters of md5('block' | cik | report_date | schedule_identity | block_key
--                           [ | id_label_key ]). Unique over all blocks (test, error).
--
-- T7 (2026-11-30): the logic lives in the macro block_check (macros/block_check.sql), so that the seeded trial
-- (int_block_seeded_trial) runs the same sums, statuses and hints on a copy of the membership. Here it runs once, on
-- the real membership and values, as one scenario ('') over every filing; the output is unchanged by the move
-- (scripts/totals/q_t7_1_identical.sql, EXCEPT ALL both ways against the T6 build).
with blocks as (
    select * from {{ ref('int_block') }}
)

, scenarios as (
    select distinct '' as scenario_id, accession from blocks
)

, members as (
    select '' as scenario_id, accession, row_index, schedule_seq, member_kind, member_context_id, member_row_index
        , member_schedule_seq, is_published
    from {{ ref('int_block_member') }}
)

, position_values as (
    select '' as scenario_id, accession, context_id, cast(value as decimal(38, 10)) as fv
    from {{ ref('int_field_corrected') }}
    where field = 'fair_value' and status in ('normalised', 'corrected')
)

-- rounding_only (owner ruling 2026-12-16): true on a not_tied block whose difference can be rounding alone (macro
-- block_rounding_only: at most var block_rounding_units printing units and at most half a unit per member plus half for
-- the total). The status stays not_tied; int_block_finding raises no finding for it. False on every other status.
select * exclude (scenario_id)
    , status = 'not_tied' and {{ block_rounding_only('difference_units', 'member_count') }} as rounding_only
from ({{ block_check('blocks', 'scenarios', 'members', 'position_values') }})
