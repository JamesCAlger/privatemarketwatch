-- T3 measurement: q_t3_1's candidate rows on the filings measurement 1 read (each fund's latest two plus 2026-03-31), per
-- fund, date and first-cell kind (label_total = starts with total), to set beside q_t0_1b_kinds.sql. Read-only.
with acc as (
  select accession, cik, report_date from (
    select cik, report_date, accession, dense_rank() over (partition by cik order by report_date desc) rk
    from (select distinct cik, report_date, accession from int_row_corrected)
  ) where rk <= 2 or report_date = date '2026-03-31'
), fvp as (
  select p.accession, p.row_index, p.context_id
  from stg_filed_fact_placement p
  join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
  where not p.in_hidden and p.row_index is not null and not coalesce(f.is_nil, false)
), drow as (
  select d.accession, d.row_index, s.schedule_seq, s.cik, s.report_date
  from stg_filed_document_row d join int_page_schedule s on s.accession = d.accession and s.table_index = d.table_index
  semi join acc a on a.accession = d.accession
), posrow as (
  select accession, row_index from int_page_position where placement_status = 'one_row'
  union select accession, row_index from int_name_corrected_page_cell where row_index is not null
), first_cell as (
  select accession, row_index, arg_min(text, cell_index) txt from int_page_cell where text <> '' group by 1, 2
), c as (
  select distinct d.accession, d.row_index, d.cik, d.report_date, d.schedule_seq, fc.txt
  from drow d semi join fvp v on v.accession = d.accession and v.row_index = d.row_index
  left join first_cell fc on fc.accession = d.accession and fc.row_index = d.row_index
  where not exists (select 1 from posrow p where p.accession = d.accession and p.row_index = d.row_index)
)
select cik, report_date, count(*) n_rows, count(*) filter (where regexp_matches(lower(coalesce(txt, '')), '^total')) label_total,
  count(*) filter (where not regexp_matches(lower(coalesce(txt, '')), '^total')) other
from c group by all order by cik, report_date desc
