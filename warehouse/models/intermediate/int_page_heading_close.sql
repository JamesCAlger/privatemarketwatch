-- Totals slice T4 (2026-11-30), defect 1: which headings each printed total row closes. One row per row of
-- int_page_heading_total (accession, row_index). A total row is the signal that a section ended (owner, 2026-11-30).
-- It closes the heading it totals and every heading nested under it: int_position_heading drops, for a position
-- below the total in the same schedule, every heading of level <= close_level that lies above the total. It assigns no
-- meaning to a heading and changes no amount.
--
-- The rule, in order (the first that applies decides; close_by names it):
--   label_match     the row has a label (label_key not ''), and a heading of the same schedule above it has norm_text =
--                   label_key and is still in the running stack (no heading of a higher level that is not a
--                   continuation lies between it and the total). The nearest such heading is matched_row_index;
--                   close_level is its level.
--   fund_total      no match, and the aggregate totals the whole schedule (closes_all): close_level 99 (every level).
--   kind_level      no match, and the aggregate's innermost kind has a level in this schedule (below): close_level is
--                   that level.
--   close_unmatched none of these: closes nothing (close_level null). Counted.
-- The level a kind implies, per (accession, schedule_seq, innermost kind), from the schedule's own rows; no fund rule:
--   member evidence: rows of that innermost kind whose member_key equals the letters-and-digits key of a heading above
--   the row in the schedule (the nearest such heading's level). The most frequent level (ties to the smaller) is the
--   kind's level only if it is supported by more than half of the schedule's total rows of that innermost kind.
--   Otherwise the kind has no level: its rows close nothing. A kind of none (the fund total) is handled by fund_total.
-- Version 3, chosen after seeing results (the rule as first stated had two evidence sources). Version 1 took the level
--   from label evidence first (the label_match rows of the kind, most frequent matched level), member evidence second;
--   version 2 member first, label second. Both failed in the same way: a filer tags a section with a single child on the
--   child's member too (a single-issuer industry total "Total Distributors" on an industry and issuer context; a class
--   total "Total Second Lien Debt - Non-Controlled/Affiliated" on a class and industry context), so a label match made
--   the innermost kind's level the parent's level, and every unlabelled subtotal of that kind closed the parent section
--   (version 1: 2,424 label reads of one fund lost their headings; version 2: 12 categories and 20 liens of another fund
--   lost their class section; scripts/totals/q_t4_13_label_read_moves.sql, q_t4_14_kind_evidence.sql,
--   q_t4_15_industry_evidence.sql). The member names the kind's own member; a label names what the filer printed.
-- kind_level_from: member on kind_level rows; null otherwise.
with tot as (
    select * from {{ ref('int_page_heading_total') }}
)

, head as (
    select accession, schedule_seq, row_index, level, norm_text, is_continuation
        , regexp_replace(norm_text, '[^a-z0-9]', '', 'g') as alnum_key
    from {{ ref('int_page_heading') }}
)

, label_candidate as (
    select t.accession, t.row_index, h.row_index as heading_row_index, h.level
    from tot t
    join head h
        on h.accession = t.accession and h.schedule_seq = t.schedule_seq and h.row_index < t.row_index
        and h.norm_text = t.label_key
    where t.label_key <> ''
      and not exists (
        select 1 from head x
        where x.accession = h.accession and x.schedule_seq = h.schedule_seq
          and x.row_index > h.row_index and x.row_index < t.row_index
          and x.level > h.level and not x.is_continuation)
)

, label_match as (
    select accession, row_index, arg_max(heading_row_index, heading_row_index) as matched_row_index
        , arg_max(level, heading_row_index) as matched_level
    from label_candidate
    group by 1, 2
)

, member_hit as (
    select t.accession, t.schedule_seq, t.innermost_kind, t.row_index
        , arg_max(h.level, h.row_index) as level
    from tot t
    join head h
        on h.accession = t.accession and h.schedule_seq = t.schedule_seq and h.row_index < t.row_index
        and h.alnum_key = t.member_key
    where t.member_key is not null
    group by 1, 2, 3, 4
)

, kind_rows as (
    select accession, schedule_seq, innermost_kind, count(*) as n_rows
    from tot
    where innermost_kind in ('issuer', 'industry', 'class', 'affiliation')
    group by 1, 2, 3
)

, member_evidence as (
    select accession, schedule_seq, innermost_kind, level, count(*) as n
    from member_hit
    group by 1, 2, 3, 4
)

, kind_level as (
    select k.accession, k.schedule_seq, k.innermost_kind
        , case when m.n * 2 > k.n_rows then m.level end as level
        , case when m.n * 2 > k.n_rows then 'member' end as kind_level_from
    from kind_rows k
    left join (
        select * from member_evidence
        qualify row_number() over (partition by accession, schedule_seq, innermost_kind order by n desc, level) = 1
    ) m on m.accession = k.accession and m.schedule_seq = k.schedule_seq and m.innermost_kind = k.innermost_kind
)

select
    t.accession
    , t.cik
    , t.report_date
    , t.schedule_seq
    , t.row_index
    , t.context_id
    , t.printed_label
    , t.label_kind
    , t.label_key
    , t.innermost_kind
    , t.closes_all
    , case
        when m.row_index is not null then 'label_match'
        when t.closes_all then 'fund_total'
        when kl.level is not null then 'kind_level'
        else 'close_unmatched'
      end as close_by
    , m.matched_row_index
    , case
        when m.row_index is not null then m.matched_level
        when t.closes_all then 99
        else kl.level
      end as close_level
    , case when m.row_index is null and not t.closes_all then kl.kind_level_from end as kind_level_from
from tot t
left join label_match m on m.accession = t.accession and m.row_index = t.row_index
left join kind_level kl
    on kl.accession = t.accession and kl.schedule_seq = t.schedule_seq and kl.innermost_kind = t.innermost_kind
