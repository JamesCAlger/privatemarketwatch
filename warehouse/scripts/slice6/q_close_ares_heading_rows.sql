-- Slice 6 close (2026-12-15): the headings and section closes the page read holds around rows 2095 to 2122 of one filing.
-- Read-only.
select 'heading' as part, cast(h.row_index as varchar) as row_index, to_json(h)::varchar as detail
from main.int_page_heading h
where h.accession = '0001628280-26-050307' and h.row_index between 2080 and 2122
union all
select 'close', cast(c.row_index as varchar), to_json(c)::varchar
from main.int_page_heading_close c
where c.accession = '0001628280-26-050307' and c.row_index between 2080 and 2122
union all
select 'kept ' || ph.context_id, cast(ph.heading_level as varchar), to_json(ph)::varchar
from main.int_position_heading ph
where ph.accession = '0001628280-26-050307' and ph.context_id in ('c-1844','c-1846','c-1858')
order by 1, 2
