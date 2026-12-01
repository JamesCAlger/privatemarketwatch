-- Totals slice T4: int_page_heading_total (the total rows the heading model reads, before corrections) holds exactly the
-- rows of int_page_total_row with status aggregate, plus the rows int_name_corrected_page_cell places (a correction makes
-- them a position's row after the heading model has run). Any other row on either side fails.
-- Fix round 1 (review minor 3): the excused rows are bounded. Measured 2026-11-30: 8 rows of one fund (the add_row
-- positions of the T2 record); more than 8 fails (ceiling 8, the measured value), and so does any excused row that closes
-- a heading (int_page_heading_close.close_level not null): a row that is a position after corrections must not end a
-- section.
with excused as (
    select h.accession, h.row_index
    from {{ ref('int_page_heading_total') }} h
    where not exists (select 1 from {{ ref('int_page_total_row') }} t
                      where t.accession = h.accession and t.row_index = h.row_index and t.status = 'aggregate')
      and exists (select 1 from {{ ref('int_name_corrected_page_cell') }} c
                  where c.accession = h.accession and c.row_index = h.row_index)
)

select 'heading_total_only' as side, h.accession, h.row_index
from {{ ref('int_page_heading_total') }} h
where not exists (select 1 from {{ ref('int_page_total_row') }} t
                  where t.accession = h.accession and t.row_index = h.row_index and t.status = 'aggregate')
  and not exists (select 1 from excused e where e.accession = h.accession and e.row_index = h.row_index)
union all
select 'total_row_only', t.accession, t.row_index
from {{ ref('int_page_total_row') }} t
where t.status = 'aggregate'
  and not exists (select 1 from {{ ref('int_page_heading_total') }} h where h.accession = t.accession and t.row_index = h.row_index)
union all
select 'excused_row_closes_a_heading', e.accession, e.row_index
from excused e
join {{ ref('int_page_heading_close') }} c on c.accession = e.accession and c.row_index = e.row_index
where c.close_level is not null
union all
select 'excused_rows_above_ceiling_8', min(e.accession), count(*)
from excused e
having count(*) > 8
