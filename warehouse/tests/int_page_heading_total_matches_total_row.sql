-- Totals slice T4: int_page_heading_total (the total rows the heading model reads, before corrections) holds exactly the
-- rows of int_page_total_row with status aggregate, plus the rows int_name_corrected_page_cell places (a correction makes
-- them a position's row after the heading model has run). Any other row on either side fails. Measured 2026-11-30: the
-- plus side is 8 rows of one fund (the add_row positions of the T2 record), and they close nothing (close_unmatched).
select 'heading_total_only' as side, h.accession, h.row_index
from {{ ref('int_page_heading_total') }} h
where not exists (select 1 from {{ ref('int_page_total_row') }} t
                  where t.accession = h.accession and t.row_index = h.row_index and t.status = 'aggregate')
  and not exists (select 1 from {{ ref('int_name_corrected_page_cell') }} c
                  where c.accession = h.accession and c.row_index = h.row_index)
union all
select 'total_row_only', t.accession, t.row_index
from {{ ref('int_page_total_row') }} t
where t.status = 'aggregate'
  and not exists (select 1 from {{ ref('int_page_heading_total') }} h where h.accession = t.accession and h.row_index = t.row_index)
