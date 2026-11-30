-- T4 defects 2 and 3, per fund, before (snapshot of int_page_heading at 5b6056eb, scratch/2026-11-30_totals_t4/snap) and
-- after (the current int_page_heading): heading rows; rows that carry facts (defect 2; 0 before by construction); page-top
-- repeats taken as continuations (is_page_top_run, not is_continued, is_continuation); page-top repeats whose section a
-- total closed (defect 3, after only); headings whose level changed (same accession and row on both sides). Read-only.
-- Run from warehouse/.
with b as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_page_heading_before.parquet'))
, a as (select * from int_page_heading)
, cnt as (
    select 'before' as side, cik, count(*) as headings, 0 as with_facts
        , count(*) filter (where is_page_top_run and not is_continued and is_continuation) as page_top_continuations
        , null::bigint as page_top_repeat_closed
    from b group by all
    union all
    select 'after', cik, count(*), count(*) filter (where heading_with_facts)
        , count(*) filter (where is_page_top_run and not is_continued and is_continuation)
        , count(*) filter (where page_top_repeat_closed)
    from a group by all
)
, lvl as (
    select a.cik, count(*) as level_changed
        , count(*) filter (where a.is_continuation <> b.is_continuation) as continuation_changed
    from a join b on a.accession = b.accession and a.row_index = b.row_index
    where a.level <> b.level or a.is_continuation <> b.is_continuation
    group by all
)
select c.*, l.level_changed, l.continuation_changed
from cnt c left join lvl l on l.cik = c.cik and c.side = 'after'
order by c.cik, c.side desc
