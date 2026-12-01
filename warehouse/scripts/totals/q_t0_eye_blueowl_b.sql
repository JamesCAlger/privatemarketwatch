-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_eye_blueowl_b.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: Eye check, printed rows in a window (hard-coded accession and window)
-- Rule set: none
-- Read-only: select only, no write.
-- Eye check: printed rows of one filing in a row_index window, with cells, fact count, whether the row is a position's
-- printed row, a heading (int_page_heading), and its fair-value fact value. Edit the accession and window below.
with p as (select '0001812554-26-000060' as accession, 755 as lo, 800 as hi),
posrow as (
  select accession, row_index, min(context_id) ctx from int_page_position where placement_status = 'one_row' group by 1, 2
), fv as (
  select pl.accession, pl.row_index, max(f.value_numeric) fv
  from stg_filed_fact_placement pl join stg_filed_fact f on f.accession = pl.accession and f.fact_id = pl.fact_id
  where f.concept_local = 'InvestmentOwnedAtFairValue' and not pl.in_hidden group by 1, 2
)
select d.row_index, d.table_index t, d.fact_count fc, pr.ctx is not null as is_pos, h.level as hlev, h.is_continuation as hcont, fv.fv,
  array_to_string(list_filter(d.cells, x -> trim(x) <> ''), ' | ')[1:150] cells
from stg_filed_document_row d join p on d.accession = p.accession and d.row_index between p.lo and p.hi
left join posrow pr on pr.accession = d.accession and pr.row_index = d.row_index
left join int_page_heading h on h.accession = d.accession and h.row_index = d.row_index
left join fv on fv.accession = d.accession and fv.row_index = d.row_index
where len(list_filter(d.cells, x -> trim(x) <> '')) > 0
order by d.row_index

