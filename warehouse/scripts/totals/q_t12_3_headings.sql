-- Totals slice T12, final counts: the heading defects T4 addressed, as they stand now (the "before" figures are T4's,
-- measured on the 5b6056eb snapshot, which is not kept). Held class rows per fund for the three constraints the defects
-- touched (int_text_class_held); heading rows with facts (defect 2) and page-top repeats read as continuations (defect 3,
-- int_page_heading); closing rows per fund and rule (int_page_heading_close). Read-only. Run from warehouse/.
select 'held' as part, cik, constraint_name as k, count(*) as n
from main.int_text_class_held
where constraint_name in ('superseded_section_heading', 'heading_conflict', 'cell_differs_from_heading')
group by all
union all
select 'heading_with_facts', cik, null, count(*) from main.int_page_heading where heading_with_facts group by all
union all
select 'page_top_continuation', cik, null, count(*) from main.int_page_heading
where is_page_top_run and not is_continued and is_continuation group by all
union all
select 'page_top_repeat_closed', cik, null, count(*) from main.int_page_heading where page_top_repeat_closed group by all
union all
select 'close_by', cik, close_by, count(*) from main.int_page_heading_close group by all
order by part, cik, k
