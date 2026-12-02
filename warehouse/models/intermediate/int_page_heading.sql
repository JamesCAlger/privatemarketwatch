-- Decides which rows of the schedule tables are heading rows, and how they stack (text slice P4, 2026-11-26; runs
-- added in fix round 1). One row per heading row: (accession, row_index). Says nothing about what a heading means
-- (industry, section, issuer, brand): a later slice.
--
-- A heading row: a row of a schedule table that has a header (int_page_table header_status one_line or two_lines),
-- below the last header line, with no facts (fact_count 0) and exactly one non-empty cell (int_page_cell). Rows above
-- the first position row count too ("Biotechnology" under the header, before the first loan). Rows of tables without
-- a header are not read here.
-- Totals slice T4 (2026-11-30), defect 2: a row that carries facts is also a heading row (heading_with_facts true) when
-- exactly one of its non-empty cells is text (macro page_cell_shape; the other cells are numbers, percents, marks or
-- empty markers), every fact placed on it is on a context of role aggregate or is nil (prints no value), none is on a
-- position context, its text is not a "Total" label (seed role_pattern r4_total), it is not a position's printed row
-- (int_page_position one_row; fix round 1), and the next row of its table with a non-empty cell carries a fact of a
-- position context. text and col_start are then the text cell's. Such a row is a
-- heading that opens the block below it; where it carries an aggregate's fair value it is also a printed total row
-- (int_page_heading_total), which closes only headings above it (int_page_heading_close).
-- col_start, text: the one cell's true first column and text (macro page_text).
-- schedule_seq: the schedule of the heading's table (int_page_schedule).
-- Runs: the data rows of one schedule (rows below the header lines that have a non-empty cell, in every table of the
-- schedule) are put in document order (row_index). A run is a maximal stretch of consecutive heading rows in that
-- order. Rows with no text, header lines and titles are not data rows, so blank rows and a page break with a repeated
-- header do not end a run; any other data row (a position, a subtotal, a note with two cells) does. A run never
-- crosses a schedule boundary.
--   run_length            heading rows in the run.
--   run_position          1 for the run's first (top) heading, up to run_length.
--   depth_from_bottom     run_length - run_position: 0 for the heading directly above the rows that follow, 1 for the
--                         one above it, and so on. A feature, not the level.
-- Level (fix round 2), still no meaning:
--   norm_text             macro page_heading_key: lower case, the word 'continued' (with brackets around it if any),
--                         bracketed marks of 1 to 3 letters or digits and all white space removed.
--   is_page_top_run       the run's first heading is the first data row of its table, and that table is not the first
--                         table of the schedule (the run sits directly under a repeated header at a page top).
--   is_continuation       the text contains 'continued', or the heading is in a page-top run, its norm_text appeared
--                         earlier in the same schedule (a repeat of the running stack), and (totals slice T4, defect 3)
--                         the section it repeats is still open: no printed total row of the schedule
--                         (int_page_heading_total) lies between the latest earlier heading of that norm_text and this one
--                         whose label_key equals the norm_text or that totals the whole schedule (closes_all).
--                         A different heading at the same level, or a new heading above that level, also displaces
--                         the earlier section. An explicit 'continued' marker still takes precedence.
--   page_top_repeat_closed  (T4) a page-top heading whose norm_text appeared earlier but whose section such a total
--                         closed: a new heading, not a continuation.
--   level                 the most frequent depth_from_bottom of the heading's norm_text in its schedule (the filing's
--                         schedules are counted apart: a joint venture's schedule has fewer levels, and mixing them
--                         gave the fund's 'First Lien Debt' the joint venture's level), counting only occurrences that
--                         did not look like continuations before the level was known; ties go to the larger depth.
--                         A norm_text seen only as continuations
--                         takes the depth of its first occurrence in the schedule (its own depth when it is the first). So 'Equity (continued)' and 'Equity' share one level, and a page-top repeat
--                         that drops a level keeps each heading at the level its text has elsewhere.
-- Plain features, not a classification:
--   is_continued          the lowercased text contains 'continued'.
--   next_row_kind         the next row of the same table that has a non-empty cell: heading (a heading row),
--                         position (the printed row of a position, int_page_position one_row), other, or
--                         end_of_table when no such row follows in the table.
--   seen_in_prior_filing  the same text is a heading row in the fund's previous filing here (the accession with the
--                         latest report_date before this one among int_page_table's filings of the same cik); null for
--                         the fund's first filing.
with recursive header_table as (
    select t.accession, t.table_index, t.cik, t.report_date, t.header_last_row_in_table, s.schedule_seq
    from {{ ref('int_page_table') }} t
    join {{ ref('int_page_schedule') }} s on s.accession = t.accession and s.table_index = t.table_index
    where t.header_status in ('one_line', 'two_lines')
)

, data_row as (
    -- every row below the header that has a non-empty cell
    select
        c.accession
        , c.table_index
        , c.row_index
        , c.row_in_table
        , max(c.row_fact_count) as row_fact_count
        , count(*) as non_empty_cells
        , min(c.col_start) as col_start
        , min(c.text) as first_text
        , count(*) filter (where {{ page_cell_shape('c.text') }} = 'text') as text_cells
        , arg_min(c.text, c.col_start) filter (where {{ page_cell_shape('c.text') }} = 'text') as label_text
        , min(c.col_start) filter (where {{ page_cell_shape('c.text') }} = 'text') as label_col_start
    from {{ ref('int_page_cell') }} c
    join header_table h
        on h.accession = c.accession and h.table_index = c.table_index and c.row_in_table > h.header_last_row_in_table
    group by 1, 2, 3, 4
)

, row_fact as (
    -- T4 defect 2: what the facts placed on a data row are
    select
        p.accession
        , p.row_index
        , bool_and(coalesce(x.role, '') = 'aggregate'
            or coalesce(f.is_nil, false) or (f.value_numeric is null and coalesce(f.value_text, '') = '')) as quiet
        , bool_or(coalesce(x.role, '') = 'position') as has_position_fact
    from {{ ref('stg_filed_fact_placement') }} p
    semi join data_row d on d.accession = p.accession and d.row_index = p.row_index
    join {{ ref('stg_filed_fact') }} f on f.accession = p.accession and f.fact_id = p.fact_id
    left join {{ ref('int_source_row') }} x on x.accession = p.accession and x.context_id = p.context_id
    group by 1, 2
)

, total_pattern as (
    select max(pattern) filter (where pattern_id = 'r4_total') as pattern from {{ ref('role_pattern') }}
)

, with_facts as (
    select
        d.*
        , coalesce(rf.quiet, true) as quiet
        , coalesce(rf.has_position_fact, false) as has_position_fact
        , coalesce(lead(coalesce(rf.has_position_fact, false)) over (
            partition by d.accession, d.table_index order by d.row_in_table), false) as next_has_position_fact
    from data_row d
    left join row_fact rf on rf.accession = d.accession and rf.row_index = d.row_index
)

, position_row as (
    select distinct accession, row_index
    from {{ ref('int_page_position') }}
    where placement_status = 'one_row'
)

, kinded0 as (
    select
        d.*
        , d.row_fact_count > 0 and d.text_cells = 1 and d.quiet and not d.has_position_fact and d.next_has_position_fact
            and not regexp_matches(lower(d.label_text), tp.pattern)
            -- fix round 1 (review minor 2): never a position's own printed row
            and pr.row_index is null as heading_with_facts
    from with_facts d
    cross join total_pattern tp
    left join position_row pr on pr.accession = d.accession and pr.row_index = d.row_index
)

, kinded as (
    select
        d.* exclude (col_start, first_text)
        , case when d.heading_with_facts then d.label_col_start else d.col_start end as col_start
        , case when d.heading_with_facts then d.label_text else d.first_text end as first_text
        , h.schedule_seq
        , (d.row_fact_count = 0 and d.non_empty_cells = 1) or d.heading_with_facts as is_heading
        , case
            when (d.row_fact_count = 0 and d.non_empty_cells = 1) or d.heading_with_facts then 'heading'
            when p.row_index is not null then 'position'
            else 'other'
        end as row_kind
    from kinded0 d
    join header_table h on h.accession = d.accession and h.table_index = d.table_index
    left join position_row p on p.accession = d.accession and p.row_index = d.row_index
)

, with_run as (
    select
        k.*
        , coalesce(lead(k.row_kind) over (partition by k.accession, k.table_index order by k.row_in_table), 'end_of_table')
            as next_row_kind
        -- rows that are not headings, counted up to this row: constant along a run of headings
        , sum(case when k.is_heading then 0 else 1 end) over (
            partition by k.accession, k.schedule_seq order by k.row_index rows between unbounded preceding and current row)
            as run_group
        , min(k.row_in_table) over (partition by k.accession, k.table_index) as table_first_data_row
        , min(k.table_index) over (partition by k.accession, k.schedule_seq) as schedule_first_table
    from kinded k
)

, heading as (
    select
        w.accession
        , w.table_index
        , w.row_index
        , w.row_in_table
        , w.schedule_seq
        , w.col_start
        , w.first_text as text
        , w.heading_with_facts
        , w.next_row_kind
        , w.table_first_data_row
        , w.schedule_first_table
        , count(*) over run as run_length
        , row_number() over (run order by w.row_index) as run_position
        , first_value(w.row_in_table) over (run order by w.row_index) as run_start_row_in_table
        , first_value(w.table_index) over (run order by w.row_index) as run_start_table
        , first_value(w.table_first_data_row) over (run order by w.row_index) as run_start_table_first_data_row
        , h.cik
        , h.report_date
    from with_run w
    join header_table h on h.accession = w.accession and h.table_index = w.table_index
    where w.is_heading
    window run as (partition by w.accession, w.schedule_seq, w.run_group)
)

, featured as (
    select
        h.*
        , h.run_length - h.run_position as depth_from_bottom
        , strpos(lower(h.text), 'continued') > 0 as is_continued
        , {{ page_heading_key('h.text') }} as norm_text
        , h.run_start_row_in_table = h.run_start_table_first_data_row and h.run_start_table <> h.schedule_first_table
            as is_page_top_run
    from heading h
)

, repeat as (
    select
        f.*
        , max(f.row_index) over (
            partition by f.accession, f.schedule_seq, f.norm_text order by f.row_index
            rows between unbounded preceding and 1 preceding) as prev_row_index
    from featured f
)

, closer as (
    -- T4 defect 3: printed totals that close a section by name, or the whole schedule
    select accession, schedule_seq, row_index, label_key, closes_all
    from {{ ref('int_page_heading_total') }}
    where label_key <> '' or closes_all
)

, closed_repeat as (
    select distinct r.accession, r.row_index
    from repeat r
    join closer t
        on t.accession = r.accession and t.schedule_seq = r.schedule_seq
        and t.row_index > r.prev_row_index and t.row_index < r.row_index
        and (t.closes_all or t.label_key = r.norm_text)
    where r.is_page_top_run and r.prev_row_index is not null
)

, continued as (
    select
        r.*
        , r.is_page_top_run and r.prev_row_index is not null and cr.row_index is not null as page_top_repeat_closed
        , r.is_continued
            or (r.is_page_top_run and r.prev_row_index is not null and cr.row_index is null)
            as candidate_continuation
    from repeat r
    left join closed_repeat cr on cr.accession = r.accession and cr.row_index = r.row_index
)

, text_level as (
    -- the most frequent depth of each normalised text in the schedule over occurrences that are not continuations;
    -- ties go to the larger depth
    select accession, schedule_seq, norm_text, depth_from_bottom as level
    from (
        select accession, schedule_seq, norm_text, depth_from_bottom, count(*) as n
        from continued
        where not candidate_continuation
        group by 1, 2, 3, 4
    )
    qualify row_number() over (partition by accession, schedule_seq, norm_text order by n desc, depth_from_bottom desc) = 1
)

, first_depth as (
    select accession, schedule_seq, norm_text, arg_min(depth_from_bottom, row_index) as first_depth
    from continued
    group by 1, 2, 3
)

, levelled as (
    select c.*, coalesce(tl.level, fd.first_depth) as level
    from continued c
    left join text_level tl on tl.accession = c.accession and tl.schedule_seq = c.schedule_seq and tl.norm_text = c.norm_text
    left join first_depth fd on fd.accession = c.accession and fd.schedule_seq = c.schedule_seq and fd.norm_text = c.norm_text
)

, level_repeat as (
    select
        l.*
        , lag(l.norm_text) over (
            partition by l.accession, l.schedule_seq, l.level order by l.row_index
          ) as previous_level_text
    from levelled l
)

, level_start as (
    select
        r.*
        , not r.candidate_continuation or (not r.is_continued and r.norm_text is distinct from r.previous_level_text)
            as starts_level
    from level_repeat r
)

, section_start as (
    select accession, schedule_seq, row_index, level
    from level_start
    where starts_level
    union
    -- A reopened higher section can itself displace lower repeats. Every step goes down a level.
    select h.accession, h.schedule_seq, h.row_index, h.level
    from section_start a
    join level_start h
        on a.accession = h.accession and a.schedule_seq = h.schedule_seq and a.level > h.level
        and a.row_index > h.prev_row_index and a.row_index < h.row_index
    where not h.starts_level and not h.is_continued
)

, active_repeat as (
    select h.*, a.row_index is null as is_continuation
    from level_start h
    left join section_start a on a.accession = h.accession and a.schedule_seq = h.schedule_seq
        and a.row_index = h.row_index
)

, filing_order as (
    select cik, accession, dense_rank() over (partition by cik order by report_date, accession) as filing_seq
    from (select distinct cik, accession, report_date from {{ ref('int_page_table') }})
)

, filing_text as (
    select distinct h.cik, f.filing_seq, h.text
    from heading h
    join filing_order f on f.accession = h.accession
)

select
    c.accession
    , c.row_index
    , c.table_index
    , c.row_in_table
    , c.cik
    , c.report_date
    , c.schedule_seq
    , c.col_start
    , c.text
    , c.norm_text
    , c.run_length
    , c.run_position
    , c.depth_from_bottom
    , c.is_page_top_run
    , c.is_continuation
    , c.level
    , c.is_continued
    , c.next_row_kind
    , case
        when f.filing_seq = 1 then null
        else pt.text is not null
    end as seen_in_prior_filing
    , c.heading_with_facts
    , c.page_top_repeat_closed
from active_repeat c
join filing_order f on f.accession = c.accession
left join filing_text pt on pt.cik = c.cik and pt.filing_seq = f.filing_seq - 1 and pt.text = c.text
