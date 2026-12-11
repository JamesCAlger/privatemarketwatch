-- Totals slice T5 (2026-11-30): how each printed total's block opens. One row per printed total row of status aggregate
-- whose aggregate is not a twin (int_page_total_row; a twin is never its own block): (accession, row_index). Decides which
-- rows belong to the block, never an amount. int_block_member lists the members, int_block the status.
--
-- Rows the block can hold: the printed rows of positions after corrections, published or not (int_page_position one_row,
-- and int_name_corrected_page_cell for a position a correction placed: the corrected page placement slice L uses), in
-- the total's schedule (int_page_schedule) and printed above it. Every total seen is printed below its block.
--
-- GENERAL steps (no fund rule; T4's closing in int_page_heading_close):
--   fund_total     (close_by fund_total) open_row -1: every position above the total in its schedule.
--   label_match,   (close_by label_match / member_match) the block opens at the heading T4 matched, taken back to the
--   member_match   start of its continuation chain (below). Members: positions strictly between that heading and the total.
-- LAYOUT RULES (int_block_layout_rule, the fund's own, in force at the report date) come before the general step where
-- they apply, because they describe the fund's layout:
--   unlabelled_open nearest_heading: (unlabelled total, innermost kind in kinds) the nearest heading of the rule's level
--                  above the total, still in the stack (no heading of a higher level that is not a continuation between),
--                  taken back to its chain start.
--   unlabelled_open first_column_row: the later of the nearest heading above (any level) and the row above the nearest
--                  position row above whose first column (col_start 0) holds text.
--   label_heading  (label key in label_keys) heading: the nearest heading above whose norm_text is heading_key, still in
--                  the stack (no new heading at the same or a higher level between), taken back to its chain start; schedule_start: -1; nothing: no opening (members come only
--                  from other_schedule or line_member).
--   affiliation_in_class: no opening row; int_block_member takes the positions by their heading's affiliation words.
--   other_schedule and line_member ADD members to whatever opened the block (int_block_member).
-- Continuation chain of a heading: walking back over earlier headings of the same schedule and norm_text while the later
--   one is a continuation (int_page_heading.is_continuation) and no closing total row (int_page_heading_close, close_level
--   >= the heading's level) and no non-continuation heading at the same or a higher level lies between them. A page-top repeat or a
--   "(continued)" heading thus opens nothing new; its section opened at the first heading of the chain.
-- line_item: the total row is a printed line, not a sum of rows: a cash bucket (label_kind cash, role rule 5), or a row
--   whose label key a line_member rule in force names. It has no members.
-- open_rule_id: the rule that opened the block (null: a general step or nothing). open_by: general:<close_by>,
-- rule:<layout>, or none. general_by and general_open_row: the general step's opening, kept beside the rule's; where the
-- rule finds no member, int_block_member falls back to it (fix round 1, controller ruling 17).
with total as (
    select
        t.accession
        , t.cik
        , t.report_date
        , t.schedule_seq
        , t.row_index
        , t.context_id
        , t.printed_label
        , t.label_kind
        , t.printed_fair_value
        , t.level as agg_level
        , t.block_key
        , t.role_rule
        , case when t.printed_label is null then '' else {{ page_total_label_key('t.printed_label') }} end as label_key
        , ht.innermost_kind
        , c.close_by
        , c.matched_row_index
    from {{ ref('int_page_total_row') }} t
    left join {{ ref('int_page_heading_total') }} ht on ht.accession = t.accession and ht.row_index = t.row_index
    left join {{ ref('int_page_heading_close') }} c on c.accession = t.accession and c.row_index = t.row_index
    where t.status = 'aggregate' and t.twin_of is null
)

, rule as (
    -- every rule of the total's fund in force at its report date, beside the total
    select r.*, t.accession, t.row_index, t.label_kind, t.label_key, t.innermost_kind
    from {{ ref('int_block_layout_rule') }} r
    join total t
        on t.cik = r.cik
        and (r.valid_from is null or t.report_date >= r.valid_from)
        and (r.valid_to is null or t.report_date <= r.valid_to)
)

, open_rule as (
    -- the one rule that opens the block (the loader refuses two rules in force that claim one total; test
    -- int_block_open_one_rule)
    select accession, row_index, rule_id, layout, opens_at, level, heading_key
    from rule
    where (layout = 'unlabelled_open' and label_kind = 'none' and list_contains(kinds, innermost_kind))
       or (layout in ('label_heading', 'affiliation_in_class') and label_key <> '' and list_contains(label_keys, label_key))
)

, line_rule as (
    select distinct accession, row_index
    from rule
    where layout = 'line_member' and label_key = line_label_key
)

, head as (
    select accession, schedule_seq, row_index, level, norm_text, is_continuation
    from {{ ref('int_page_heading') }}
)

, closing as (
    select accession, schedule_seq, row_index, close_level
    from {{ ref('int_page_heading_close') }}
    where close_level is not null
)

, same_text as (
    select h.*
        , lag(h.row_index) over (partition by h.accession, h.schedule_seq, h.norm_text order by h.row_index) as prev_same
    from head h
)

, chain_cut as (
    -- a continuation that does not continue the previous heading of its text: a closing total or a new section at the same or a higher level
    -- lies between them
    select s.accession, s.row_index
    from same_text s
    join closing x
        on x.accession = s.accession and x.schedule_seq = s.schedule_seq
        and x.row_index > s.prev_same and x.row_index < s.row_index and x.close_level >= s.level
    where s.is_continuation and s.prev_same is not null
    union
    select s.accession, s.row_index
    from same_text s
    join head x
        on x.accession = s.accession and x.schedule_seq = s.schedule_seq
        and x.row_index > s.prev_same and x.row_index < s.row_index and x.level >= s.level and not x.is_continuation
    where s.is_continuation and s.prev_same is not null
)

, chain as (
    select s.accession, s.row_index
        , max(case when not s.is_continuation or s.prev_same is null or cc.row_index is not null then s.row_index end)
            over (partition by s.accession, s.schedule_seq, s.norm_text order by s.row_index
                  rows between unbounded preceding and current row) as chain_start
    from same_text s
    left join chain_cut cc on cc.accession = s.accession and cc.row_index = s.row_index
)

, rule_total as (
    select o.*, t.schedule_seq, t.innermost_kind
    from open_rule o
    join total t on t.accession = o.accession and t.row_index = o.row_index
)

, nearest_level as (
    -- unlabelled_open nearest_heading: the nearest heading of the rule's level above the total (if it is not in the
    -- stack, no earlier heading of that level is)
    select o.accession, o.row_index, o.schedule_seq, o.innermost_kind, h.row_index as heading_row, h.level
    from (select * from rule_total where layout = 'unlabelled_open' and opens_at = 'nearest_heading') o
    asof join head h
        on h.accession = o.accession and h.schedule_seq = o.schedule_seq and h.level = o.level and h.row_index < o.row_index
)

, keyed_heading as (
    -- label_heading heading: the nearest heading above whose norm_text is the rule's heading_key
    select o.accession, o.row_index, o.schedule_seq, h.row_index as heading_row, h.level
    from (select * from rule_total where layout = 'label_heading' and opens_at = 'heading') o
    asof join head h
        on h.accession = o.accession and h.schedule_seq = o.schedule_seq and h.norm_text = o.heading_key
        and h.row_index < o.row_index
)

, found_heading as (
    -- A higher non-continuation heading drops lower headings. A different heading at the same level replaces a
    -- keyed heading as well. The nearest_level search already picks the latest heading at its level.
    -- (A guard "no other unlabelled total of the same kind between them" was tried and dropped on the fitted filings: a
    -- filer that tags an issuer subtotal on the industry axis put one between an industry heading and its true industry
    -- total, and the guard left that total with no membership. A wrong opening shows as a block that does not tie.)
    select n.accession, n.row_index, n.heading_row
    from nearest_level n
    where not exists (
            select 1 from head x
            where x.accession = n.accession and x.schedule_seq = n.schedule_seq
              and x.row_index > n.heading_row and x.row_index < n.row_index and x.level > n.level and not x.is_continuation)
    union all
    select k.accession, k.row_index, k.heading_row
    from keyed_heading k
    where not exists (
            select 1 from head x
            where x.accession = k.accession and x.schedule_seq = k.schedule_seq
              and x.row_index > k.heading_row and x.row_index < k.row_index
              and x.level >= k.level and not x.is_continuation)
)

, position_row as (
    select p.accession, p.row_index, s.schedule_seq
    from {{ ref('int_page_position') }} p
    join {{ ref('int_page_schedule') }} s on s.accession = p.accession and s.table_index = p.table_index
    where p.placement_status = 'one_row'
    union
    select accession, row_index, schedule_seq
    from {{ ref('int_name_corrected_page_cell') }}
    where row_index is not null
)

, first_column_row as (
    select distinct p.accession, p.schedule_seq, p.row_index
    from position_row p
    join {{ ref('int_page_cell') }} c
        on c.accession = p.accession and c.row_index = p.row_index and c.col_start = 0 and trim(c.text) <> ''
)

, first_column_base as (
    select accession, row_index, schedule_seq
    from rule_total
    where layout = 'unlabelled_open' and opens_at = 'first_column_row'
)

, first_column_heading as (
    select o.accession, o.row_index, h.row_index as heading_row
    from first_column_base o
    asof join head h on h.accession = o.accession and h.schedule_seq = o.schedule_seq and h.row_index < o.row_index
)

, first_column_cell as (
    select o.accession, o.row_index, f.row_index as cell_row
    from first_column_base o
    asof join first_column_row f on f.accession = o.accession and f.schedule_seq = o.schedule_seq and f.row_index < o.row_index
)

, first_column_open as (
    select o.accession, o.row_index
        , case when h.heading_row is null and c.cell_row is null then null
               else greatest(coalesce(h.heading_row, -1), coalesce(c.cell_row - 1, -1)) end as open_row
    from first_column_base o
    left join first_column_heading h on h.accession = o.accession and h.row_index = o.row_index
    left join first_column_cell c on c.accession = o.accession and c.row_index = o.row_index
)

select
    t.accession
    , t.cik
    , t.report_date
    , t.schedule_seq
    , t.row_index
    , t.context_id
    , t.block_key
    , t.agg_level
    , t.printed_label
    , t.label_kind
    , t.label_key
    , t.innermost_kind
    , t.printed_fair_value
    , t.close_by
    , coalesce(t.label_kind = 'cash' and t.role_rule = 5, false) or lr.row_index is not null as is_line_item
    , o.rule_id as open_rule_id
    , case
        when o.rule_id is not null then 'rule:' || o.layout
        when t.close_by in ('fund_total', 'label_match', 'member_match') then 'general:' || t.close_by
        else 'none'
      end as open_by
    , case
        when o.layout = 'unlabelled_open' and o.opens_at = 'nearest_heading' then cf.chain_start
        when o.layout = 'unlabelled_open' and o.opens_at = 'first_column_row' then fc.open_row
        when o.layout = 'label_heading' and o.opens_at = 'heading' then cf.chain_start
        when o.layout = 'label_heading' and o.opens_at = 'schedule_start' then -1
        when o.rule_id is not null then null
        when t.close_by = 'fund_total' then -1
        when t.close_by in ('label_match', 'member_match') then cm.chain_start
      end as open_row
    -- fix round 1 (controller ruling 17): the general step's opening, whether or not a rule opened the block.
    -- int_block_member falls back to it where the block's rule finds no member.
    , case when t.close_by in ('fund_total', 'label_match', 'member_match') then 'general:' || t.close_by end as general_by
    , case
        when t.close_by = 'fund_total' then -1
        when t.close_by in ('label_match', 'member_match') then cm.chain_start
      end as general_open_row
from total t
left join line_rule lr on lr.accession = t.accession and lr.row_index = t.row_index
left join open_rule o on o.accession = t.accession and o.row_index = t.row_index
left join found_heading fh on fh.accession = t.accession and fh.row_index = t.row_index
left join chain cf on cf.accession = fh.accession and cf.row_index = fh.heading_row
left join first_column_open fc on fc.accession = t.accession and fc.row_index = t.row_index
left join chain cm on cm.accession = t.accession and cm.row_index = t.matched_row_index
