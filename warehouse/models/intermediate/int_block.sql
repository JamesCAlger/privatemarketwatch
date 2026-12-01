-- Totals slice T5 (2026-11-30): one row per printed total row of status aggregate whose aggregate is not a twin
-- (int_page_total_row; a twin is never its own block): (accession, row_index). Whether its membership is known and what
-- decided it. Sums nothing (T6 does).
--
-- membership_status
--   determined     the block holds at least one member (int_block_member)
--   line_item      the row is a printed line, not a sum of rows (a cash bucket, or a line a line_member rule names); it
--                  has no members and nothing to tie; it may itself be a member of a block (via line)
--   no_membership  nothing decides the block, or what decides it finds no row. T6 gives one finding per fund and layout
--                  ("layout not described"), not one per block (owner answer 1)
-- membership_source: what decided it: general:fund_total, general:label_match, general:member_match (the general steps),
--   rule:<layout> (the fund's layout rule that opened the block, open_rule_id), plus '+rule:other_schedule' and
--   '+rule:line_member' where such a rule added members; 'none' when nothing applied. Fix round 1 (controller ruling 17):
--   general:<close_by>+fallback(rule:<layout>) where the fund's rule found no member and the general step decided.
-- level: the aggregate's level (int_aggregate: total, subtotal, cross_subtotal, unknown). block_key: int_aggregate's,
-- without the accession.
with member as (
    select accession, row_index
        , count(*) as members
        , count(*) filter (where member_kind = 'position') as positions
        , count(*) filter (where member_kind = 'position' and is_published) as positions_published
        , count(*) filter (where member_kind = 'line') as lines
        , bool_or(via = 'other_schedule') as has_other_schedule
        , bool_or(via = 'line') as has_line
        , bool_or(via = 'fallback') as has_fallback
    from {{ ref('int_block_member') }}
    group by 1, 2
)

, add_rule as (
    -- the additive rules in force for the block (other_schedule, line_member), by label key
    select b.accession, b.row_index, list_sort(list_distinct(list(r.rule_id))) as add_rule_ids
    from {{ ref('int_block_open') }} b
    join {{ ref('int_block_layout_rule') }} r
        on r.cik = b.cik and r.layout in ('other_schedule', 'line_member') and b.label_key <> ''
        and list_contains(r.label_keys, b.label_key)
        and (r.valid_from is null or b.report_date >= r.valid_from)
        and (r.valid_to is null or b.report_date <= r.valid_to)
    group by 1, 2
)

select
    b.accession
    , b.cik
    , b.report_date
    , b.schedule_seq
    , b.row_index
    , b.context_id
    , b.block_key
    , b.agg_level as level
    , b.printed_label
    , b.label_kind
    , b.label_key
    , b.innermost_kind
    , b.printed_fair_value
    , b.close_by
    , case
        when b.is_line_item then 'line_item'
        when coalesce(m.members, 0) > 0 then 'determined'
        else 'no_membership'
      end as membership_status
    , case when b.is_line_item then 'line_item'
        when coalesce(m.has_fallback, false) then b.general_by || '+fallback(' || b.open_by || ')'
        else b.open_by
        || case when coalesce(m.has_other_schedule, false) then '+rule:other_schedule' else '' end
        || case when coalesce(m.has_line, false) then '+rule:line_member' else '' end
      end as membership_source
    , b.open_rule_id
    , a.add_rule_ids
    , b.open_row as open_row_index
    , coalesce(m.members, 0) as members
    , coalesce(m.positions, 0) as positions
    , coalesce(m.positions_published, 0) as positions_published
    , coalesce(m.lines, 0) as lines
from {{ ref('int_block_open') }} b
left join member m on m.accession = b.accession and m.row_index = b.row_index
left join add_rule a on a.accession = b.accession and a.row_index = b.row_index
