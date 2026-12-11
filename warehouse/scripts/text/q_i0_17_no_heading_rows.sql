-- Slice I task I0 (e): the printed positions with no heading row at any level (case printed_no_heading_any_level of
-- q_i0_15), one row each: the printed row, its schedule, the schedule's first heading row (if any), the nearest heading
-- above the row in the same filing ignoring schedules, the issuer cell and production's industry.
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published
)
, t as (
    select p.*, pp.row_index, pp.table_index, s.schedule_seq
    from pos p
    join int_page_position pp using (accession, context_id)
    join int_page_schedule s on s.accession = pp.accession and s.table_index = pp.table_index
    where pp.placement_status = 'one_row'
      and not exists (select 1 from int_position_heading h where h.accession = p.accession and h.context_id = p.context_id)
)
, first_h as (select accession, schedule_seq, min(row_index) as first_heading_row from int_page_heading group by 1, 2)
, prod as (select accession_number as accession, src_context_id as context_id, extracted_industry as ind from stg_holdings)
select t.cik, t.report_date, t.row_index, t.table_index, t.schedule_seq, f.first_heading_row,
    (select h.text from int_page_heading h where h.accession = t.accession and h.row_index < t.row_index order by h.row_index desc limit 1) as nearest_heading_any_schedule,
    (select h.schedule_seq from int_page_heading h where h.accession = t.accession and h.row_index < t.row_index order by h.row_index desc limit 1) as its_schedule,
    left(nc.issuer_text, 50) as issuer, pr.ind as prod_industry
from t
left join first_h f on f.accession = t.accession and f.schedule_seq = t.schedule_seq
left join int_page_name_cell nc on nc.accession = t.accession and nc.context_id = t.context_id
left join prod pr on pr.accession = t.accession and pr.context_id = t.context_id
order by 1, 2, 3
