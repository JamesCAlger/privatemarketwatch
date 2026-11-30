-- T3 measurement: candidate rows (q_t3_1) whose fair-value context has role position or comparative: the context's
-- placement status in int_page_position, its placed rows, and the row's first cell. Read-only.
with fvp as (
  select p.accession, p.row_index, p.context_id
  from stg_filed_fact_placement p
  join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
  where not p.in_hidden and p.row_index is not null and not coalesce(f.is_nil, false)
), drow as (
  select d.accession, d.row_index, s.schedule_seq, s.cik, s.report_date, s.table_index
  from stg_filed_document_row d join int_page_schedule s on s.accession = d.accession and s.table_index = d.table_index
), posrow as (
  select accession, row_index from int_page_position where placement_status = 'one_row'
  union select accession, row_index from int_name_corrected_page_cell where row_index is not null
), first_cell as (
  select accession, row_index, arg_min(text, cell_index) txt from int_page_cell where text <> '' group by 1, 2
)
select d.cik, d.report_date, d.accession, d.schedule_seq, d.table_index, d.row_index, v.context_id, sr.role, sr.is_published, pp.placement_status,
  (select list(distinct v2.row_index order by v2.row_index) from fvp v2 where v2.accession = v.accession and v2.context_id = v.context_id) fv_rows,
  fc.txt
from drow d join fvp v on v.accession = d.accession and v.row_index = d.row_index
join int_source_row sr on sr.accession = v.accession and sr.context_id = v.context_id
left join int_page_position pp on pp.accession = v.accession and pp.context_id = v.context_id
left join first_cell fc on fc.accession = d.accession and fc.row_index = d.row_index
where sr.role in ('position', 'comparative')
  and not exists (select 1 from posrow p where p.accession = d.accession and p.row_index = d.row_index)
order by 1, 2, d.row_index
