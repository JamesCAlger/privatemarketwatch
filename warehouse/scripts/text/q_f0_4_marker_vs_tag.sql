-- Text slice F task F0 (2026-12-10): can a filed footnote's printed number be recovered from the tag links? Read only.
-- The filed footnote text does not carry its printed number and the numbered footnote list is not in the page cells, so nothing
-- says directly that marker '(9)' is footnote fn-23. This asks, for the filing with page cells of the latest report date of each fund: for every
-- footnote that the tags link to at least one placed position row, is there ONE marker number printed on every one of those rows
-- (covers), and is that marker printed on no other position row (exact)? Markers per row: every bracketed number in a cell of
-- shape footnote_mark, and the bracketed numbers that end a text cell.
-- Output: one row per fund. A footnote with no single covering marker is either linked by tag more widely than its marker is
-- printed, or linked through a column header or a total (no position row marker).
with a as (
    select cik, arg_max(accession_number, report_date) as accession from stg_holdings
    where cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
      and accession_number in (select accession from int_page_cell)
    group by 1
)

, pos as (
    select distinct a.cik, p.accession, p.context_id, p.row_index
    from int_page_position p join a using (accession)
    where p.row_index is not null and p.is_published  -- current period only: the comparative schedule reuses marker numbers
)

, row_mark as (
    select distinct c.accession, c.row_index, cast(m as integer) as mark
    from int_page_cell_column c
    join a using (accession)
    , unnest(regexp_extract_all(
        case when c.shape = 'footnote_mark' then c.text else regexp_extract(c.text, '((?:\s*\(\s*\d{1,3}\s*\))+)\s*$', 1) end
        , '\(\s*(\d{1,3})\s*\)', 1)) as u (m)
    where c.shape in ('footnote_mark', 'text')
)

, fn_row as (
    select distinct pos.cik, ff.accession, ff.footnote_id, pos.row_index
    from stg_filed_fact_footnote ff
    join stg_filed_fact f on f.accession = ff.accession and f.fact_id = ff.fact_id
    join pos on pos.accession = f.accession and pos.context_id = f.context_id
)

, fn as (select cik, accession, footnote_id, count(*) as linked_rows from fn_row group by all)

, mark as (
    select rm.accession, rm.mark, count(*) as mark_rows
    from row_mark rm
    where exists (select 1 from pos where pos.accession = rm.accession and pos.row_index = rm.row_index)
    group by all
)

, pair as (
    select fr.accession, fr.footnote_id, rm.mark, count(*) as both_rows
    from fn_row fr join row_mark rm on rm.accession = fr.accession and rm.row_index = fr.row_index
    group by all
)

, best as (
    select fn.cik, fn.accession, fn.footnote_id, fn.linked_rows
        , arg_max(p.mark, p.both_rows * 1000000 - m.mark_rows) as best_mark
        , max(p.both_rows * 1000000 - m.mark_rows) as score
    from fn
    left join pair p on p.accession = fn.accession and p.footnote_id = fn.footnote_id
    left join mark m on m.accession = p.accession and m.mark = p.mark
    group by all
)

, scored as (
    select b.*, p.both_rows, m.mark_rows
        , count(*) over (partition by b.accession, b.best_mark) as footnotes_with_this_mark
    from best b
    left join pair p on p.accession = b.accession and p.footnote_id = b.footnote_id and p.mark = b.best_mark
    left join mark m on m.accession = b.accession and m.mark = b.best_mark
)

select cik, accession
    , (select count(*) from stg_filed_footnote n where n.accession = scored.accession) as footnotes_filed
    , count(*) as linked_to_a_position_row
    , count(*) filter (where both_rows = linked_rows) as one_marker_covers
    , count(*) filter (where both_rows = linked_rows and mark_rows = linked_rows) as exact
    , count(*) filter (where both_rows = linked_rows and mark_rows = linked_rows and footnotes_with_this_mark = 1) as exact_and_unique
    , count(*) filter (where both_rows >= 0.9 * linked_rows and both_rows >= 0.9 * mark_rows) as within_10_pct
    , count(*) filter (where best_mark is null) as no_marker_on_any_row
    , (select count(distinct mark) from mark where mark.accession = scored.accession) as distinct_markers_on_position_rows
from scored
group by all
order by cik
