-- Slice I task I0 (e): the positions placed after corrections (int_name_corrected_page_cell; int_position_heading does not
-- hold them). For each, the heading at the fund's industry level (Apollo 1, the others 0) found by int_position_heading's
-- own rule applied to the placed row: the nearest heading of that level above the row in the same filing and schedule,
-- dropped if a non-continuation heading of a higher level, or a total row of int_page_heading_close with close_level at or
-- above the level, lies between. One row per position, with production's extracted_industry beside it.
with p as (
    select c.accession, c.context_id, c.cik, c.report_date, c.row_index, c.schedule_seq, c.placement_status
        , case when c.cik = '0001837532' then 1 else 0 end as lvl
    from int_name_corrected_page_cell c
    join int_row_corrected r using (accession, context_id)
    where r.is_published
)
, hd as (select accession, schedule_seq, row_index, level, is_continuation, text from int_page_heading)
, at_lvl as (
    select p.*, h.row_index as h_row, h.text as h_text
    from p asof left join hd h
        on h.accession = p.accession and h.schedule_seq = p.schedule_seq and h.level = p.lvl and h.row_index < p.row_index
)
, reset0 as (
    select p.accession, p.context_id, h.row_index as r_row
    from p asof join (select * from hd where level > 0 and not is_continuation) h
        on h.accession = p.accession and h.schedule_seq = p.schedule_seq and h.row_index < p.row_index
)
, reset1 as (
    select p.accession, p.context_id, h.row_index as r_row
    from p asof join (select * from hd where level > 1 and not is_continuation) h
        on h.accession = p.accession and h.schedule_seq = p.schedule_seq and h.row_index < p.row_index
)
, close0 as (
    select p.accession, p.context_id, c.row_index as c_row
    from p asof join (select accession, schedule_seq, row_index from int_page_heading_close where close_level >= 0) c
        on c.accession = p.accession and c.schedule_seq = p.schedule_seq and c.row_index < p.row_index
)
, close1 as (
    select p.accession, p.context_id, c.row_index as c_row
    from p asof join (select accession, schedule_seq, row_index from int_page_heading_close where close_level >= 1) c
        on c.accession = p.accession and c.schedule_seq = p.schedule_seq and c.row_index < p.row_index
)
, prod as (select accession_number as accession, src_context_id as context_id, extracted_industry as ind from stg_holdings)
select a.cik, a.report_date, a.accession, a.context_id, a.row_index,
    case when a.h_row is not null
          and (case when a.lvl = 0 then r0.r_row else r1.r_row end is null or a.h_row > case when a.lvl = 0 then r0.r_row else r1.r_row end)
          and (case when a.lvl = 0 then c0.c_row else c1.c_row end is null or a.h_row >= case when a.lvl = 0 then c0.c_row else c1.c_row end)
        then trim(regexp_replace(a.h_text, '\s*\(\s*continued\s*[)0]?\s*$', '', 'i')) end as industry_heading,
    a.h_text as nearest_heading_at_level, pr.ind as prod_industry
from at_lvl a
left join reset0 r0 on r0.accession = a.accession and r0.context_id = a.context_id
left join reset1 r1 on r1.accession = a.accession and r1.context_id = a.context_id
left join close0 c0 on c0.accession = a.accession and c0.context_id = a.context_id
left join close1 c1 on c1.accession = a.accession and c1.context_id = a.context_id
left join prod pr on pr.accession = a.accession and pr.context_id = a.context_id
order by 1, 2, 5
