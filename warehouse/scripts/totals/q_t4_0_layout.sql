-- T4 diagnostic: the heading rows and printed total rows of one filing in document order (accession in the where clause;
-- edit it to look at another filing). Headings: level, depth, continuation, page-top run. Totals: label, label kind, status,
-- aggregate level and kinds. Read-only. Run from warehouse/.
with acc as (select '0001803498-22-000021' as accession)
select 'H' as k, h.schedule_seq, h.row_index, h.level::varchar as lvl, h.depth_from_bottom::varchar as depth
    , h.is_continuation::varchar as cont, h.is_page_top_run::varchar as page_top, h.text as text
from int_page_heading h semi join acc a on a.accession = h.accession
union all
select 'T', t.schedule_seq, t.row_index, t.level, array_to_string(t.kinds, ','), t.status, t.label_kind
    , coalesce(t.printed_label, '') || ' = ' || cast(t.printed_fair_value as varchar)
from int_page_total_row t semi join acc a on a.accession = t.accession
order by 2, 3
