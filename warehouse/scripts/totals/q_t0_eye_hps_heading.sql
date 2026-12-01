-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_eye_hps_heading.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: Eye check, printed rows in a window (hard-coded accession and window)
-- Rule set: none
-- Read-only: select only, no write.
-- Eye check: HPS 2026-06-30 and 2026-03-31, the document rows whose text reads "Financial Services" or "Diversified
-- Consumer Services" in the schedule tables (heading or not, with fact count), to see why R1 opened the block far above.
select d.accession, d.row_index, d.table_index, d.fact_count, h.level, h.is_continuation,
  array_to_string(list_filter(d.cells, x -> trim(x) <> ''), ' | ')[1:120] cells
from stg_filed_document_row d
left join int_page_heading h on h.accession = d.accession and h.row_index = d.row_index
where d.accession in ('0001628280-26-056772', '0001628280-26-033248')
  and (array_to_string(d.cells, ' ') ilike '%financial services%' or array_to_string(d.cells, ' ') ilike '%diversified consumer services%')
  and d.row_index between 400 and 1400
order by d.accession, d.row_index
