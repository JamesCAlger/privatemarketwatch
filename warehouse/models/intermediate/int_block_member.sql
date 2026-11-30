-- Totals slice T5 (2026-11-30): the rows that belong to each printed total's block. One row per (accession, row_index of
-- the total, member_context_id). Decides membership only; it changes no amount and sums nothing (T6 sums).
--
-- From int_block_open (one row per block; line items have no members):
--   via open            positions printed strictly between open_row and the total, in the total's schedule (open_row -1:
--                       from the schedule's start)
--   via affiliation     (rule affiliation_in_class) positions printed above the total in its schedule whose heading at the
--                       rule's heading_level (int_position_heading) ends in ' - ' and an affiliation whose key (macro
--                       page_heading_key of the text after the last ' - ') is in the rule's affiliation_keys
--   via other_schedule  (rule other_schedule) positions printed in ANOTHER schedule of the filing whose nearest heading
--                       (int_position_heading heading_rank 1) has a page_heading_key in the rule's heading_keys
--   via line            (rule line_member) the nearest printed total row above the total in its schedule whose label key
--                       is the rule's line_label_key: a printed line (member_kind line), not a position
-- A position is a printed position row after corrections, published or not (int_page_position one_row, and
-- int_name_corrected_page_cell for a position a correction placed); is_published from int_row_corrected. Nested blocks
-- share members: a position belongs to every block that holds it.
--   via fallback        (fix round 1, controller ruling 17) a block a fund rule opened, whose rules find no member: the
--                       positions between the general step's opening (int_block_open.general_open_row) and the total
-- Fix round 1: no dedupe. A member found twice for one block (two routes, or one position placed on two rows) stays twice
-- and fails test int_block_member_once.
with blk as (
    select * from {{ ref('int_block_open') }} where not is_line_item
)

, rule as (
    select r.*, b.accession, b.row_index
    from {{ ref('int_block_layout_rule') }} r
    join blk b
        on b.cik = r.cik and b.label_key <> '' and list_contains(r.label_keys, b.label_key)
        and (r.valid_from is null or b.report_date >= r.valid_from)
        and (r.valid_to is null or b.report_date <= r.valid_to)
)

, position as (
    select p.accession, p.context_id, p.row_index, s.schedule_seq
    from {{ ref('int_page_position') }} p
    join {{ ref('int_page_schedule') }} s on s.accession = p.accession and s.table_index = p.table_index
    where p.placement_status = 'one_row'
    union
    select accession, context_id, row_index, schedule_seq
    from {{ ref('int_name_corrected_page_cell') }}
    where row_index is not null
)

, by_open as (
    select b.accession, b.row_index, p.context_id, p.row_index as member_row_index, p.schedule_seq as member_schedule_seq
        , 'position' as member_kind, 'open' as via, 1 as via_order
    from blk b
    join position p
        on p.accession = b.accession and p.schedule_seq = b.schedule_seq
        and p.row_index > b.open_row and p.row_index < b.row_index
    where b.open_row is not null
)

, by_affiliation as (
    select r.accession, r.row_index, p.context_id, p.row_index, p.schedule_seq, 'position', 'affiliation', 2
    from rule r
    join blk b on b.accession = r.accession and b.row_index = r.row_index
    join position p on p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index < b.row_index
    join {{ ref('int_position_heading') }} h
        on h.accession = p.accession and h.context_id = p.context_id and h.heading_level = r.heading_level
    where r.layout = 'affiliation_in_class'
      and list_contains(r.affiliation_keys, {{ page_heading_key("regexp_extract(h.text, '^.* - (.*)$', 1)") }})
)

, by_other_schedule as (
    select r.accession, r.row_index, p.context_id, p.row_index, p.schedule_seq, 'position', 'other_schedule', 3
    from rule r
    join blk b on b.accession = r.accession and b.row_index = r.row_index
    join position p on p.accession = b.accession and p.schedule_seq <> b.schedule_seq
    join {{ ref('int_position_heading') }} h
        on h.accession = p.accession and h.context_id = p.context_id and h.heading_rank = 1
    where r.layout = 'other_schedule'
      and list_contains(r.heading_keys, {{ page_heading_key('h.text') }})
)

, line_row as (
    select accession, schedule_seq, row_index, context_id, label_key
    from {{ ref('int_block_open') }}
    where is_line_item
)

, by_line as (
    select r.accession, r.row_index, l.context_id, l.row_index, l.schedule_seq, 'line', 'line', 4
    from (select r.*, b.schedule_seq from rule r join blk b on b.accession = r.accession and b.row_index = r.row_index
          where r.layout = 'line_member') r
    asof join (select * from line_row) l
        on l.accession = r.accession and l.schedule_seq = r.schedule_seq and l.label_key = r.line_label_key
        and l.row_index < r.row_index
)

, found_first as (
    select * from by_open
    union all select * from by_affiliation
    union all select * from by_other_schedule
    union all select * from by_line
)

, by_fallback as (
    -- fix round 1 (controller ruling 17): a block a fund rule opened (open_rule_id) whose rules find no member falls back to
    -- the general step's opening (general_open_row), if there is one
    select b.accession, b.row_index, p.context_id, p.row_index, p.schedule_seq, 'position', 'fallback', 5
    from blk b
    join position p
        on p.accession = b.accession and p.schedule_seq = b.schedule_seq
        and p.row_index > b.general_open_row and p.row_index < b.row_index
    where b.open_rule_id is not null and b.general_open_row is not null
      and not exists (select 1 from found_first f where f.accession = b.accession and f.row_index = b.row_index)
)

, found as (
    select * from found_first
    union all select * from by_fallback
)

select
    f.accession
    , b.cik
    , b.report_date
    , f.row_index
    , b.schedule_seq
    , b.block_key
    , f.member_kind
    , f.context_id as member_context_id
    , f.member_row_index
    , f.member_schedule_seq
    , case when f.member_kind = 'position' then coalesce(rc.is_published, false) end as is_published
    , f.via
from found f
join blk b on b.accession = f.accession and b.row_index = f.row_index
left join {{ ref('int_row_corrected') }} rc on rc.accession = f.accession and rc.context_id = f.context_id
