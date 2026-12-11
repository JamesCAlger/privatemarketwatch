-- Decides which heading rows sit above each position's printed row (text slice P4, 2026-11-26; by depth in fix round 1,
-- by level in fix round 2). One row per (accession, context_id, heading_level). Assigns no meaning to a heading.
--
-- For each position with a printed row (int_page_position placement_status one_row), only headings of the same filing
-- and the same schedule (int_page_schedule.schedule_seq of the position's table) whose row_index is below the
-- position's (above it on the page) are looked at. Headings carry across the page tables of one schedule, never into
-- the next schedule.
-- For each level L from 0 to 3 (int_page_heading.level, the level of the heading's normalised text in the filing): the
-- nearest such heading at level L, dropped if a heading of a higher level that is not a continuation
-- (int_page_heading.is_continuation false) lies between it and the position. A new section therefore drops the old
-- industry; a page-top repeat of the running stack ("Equity (continued)") does not, and counts as its text at its
-- level. Headings above level 3 are not taken, but they still drop the lower ones.
-- Totals slice T4 (2026-11-30), defect 1: a printed total row closes sections. A heading at level L is also dropped
-- when a total row of int_page_heading_close with close_level >= L lies between it and the position (same schedule).
-- A heading printed on the total's own row is kept (it opens the block below).
-- heading_rank: 1 for the kept heading nearest the position, 2 for the next, and so on. distance_rows: the position's
-- row_index minus the heading's (document rows, counting rows of every table in between). same_table: the heading
-- sits in the position's own table. A position with no heading kept has no row.
-- Text slice I task I2 (2026-12-07): the logic below the printed rows is macro position_heading (macros/position_heading.sql),
-- moved there unchanged; int_industry_corrected_page calls the same macro for the positions placed after corrections.
with placed_position as (
    select p.accession, p.context_id, p.is_published, p.row_index, p.table_index, s.schedule_seq
    from {{ ref('int_page_position') }} p
    join {{ ref('int_page_schedule') }} s on s.accession = p.accession and s.table_index = p.table_index
    where p.placement_status = 'one_row'
)

select * from (
{{ position_heading('placed_position') }}
)
