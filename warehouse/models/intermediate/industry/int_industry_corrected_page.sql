-- Text slice I task I2 (2026-12-07): the industry heading read for the positions a correction made published that the page
-- read has no printed row for (int_name_corrected_page_cell, L11 part B: 60 on 2026-12-07, in two funds). Pattern of
-- int_class_corrected_page. int_position_heading holds positions of int_page_position only, so these positions have no heading
-- there (int_industry_heading_match reads them no_heading_at_level). Here the printed row int_name_corrected_page_cell placed
-- them on (placement_status one_row) is read with the SAME definitions as the page read: macro position_heading (the body of
-- int_position_heading) for the headings above the row, then macro industry_heading_read (the body of
-- int_industry_heading_match) for the fund's industry_heading rule. One row per such position that is published after
-- corrections; columns as int_industry_heading_match, plus row_index and schedule_seq of the placed row.
-- A position not placed on one row (several_rows, not_placed) has no printed row to read: it is read with no heading
-- (heading_reading no_heading_at_level where a rule is in force), never guessed.
-- Sits on the corrected side (reads int_row_corrected and int_name_corrected_page_cell); production is not read. Placement is
-- where the filer's inline document puts the facts; nothing here says the heading names the company's industry.
with placed as (
    select c.accession, c.context_id, true as is_published, c.row_index, c.table_index, c.schedule_seq
    from {{ ref('int_name_corrected_page_cell') }} c
    join {{ ref('int_row_corrected') }} r on r.accession = c.accession and r.context_id = c.context_id
    where r.is_published and c.placement_status = 'one_row' and c.row_index is not null
)

, pos as (
    select r.accession, r.context_id, r.cik, r.report_date
    from {{ ref('int_name_corrected_page_cell') }} c
    join {{ ref('int_row_corrected') }} r on r.accession = c.accession and r.context_id = c.context_id
    where r.is_published
)

, heading as (
    select * from ({{ position_heading('placed') }})
)

select h.*, p.row_index, p.schedule_seq
from ({{ industry_heading_read('pos', 'heading') }}) h
left join placed p on p.accession = h.accession and p.context_id = h.context_id
