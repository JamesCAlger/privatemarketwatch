-- Text slice L task L1, 2026-11-27: (1) the labels whose trailing number is held because the page prints it, by fund,
-- quarter and context count; (2) the Apollo-style marker contexts where the label spells the phrase differently from
-- the rule (case). Read-only.
select 'held' as what, right(cik, 4) as fund, cast(report_date as varchar) as qtr, label as text, count(*) as contexts
from int_label where row_number_held is not null
group by 1, 2, 3, 4
union all
select 'marker spelled differently', right(cik, 4), cast(report_date as varchar), marker_text, count(*)
from int_label where marker_text is not null and marker_text <> 'Investment Type'
group by 1, 2, 3, 4
order by 1, 3
