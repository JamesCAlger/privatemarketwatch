-- T3 measurement (before the model): printed total-row candidates on every selected filing, the measurement-1 definition
-- (visible fair-value fact through concept_map, schedule table, not the printed row of any position, published or not,
-- nor a row int_name_corrected_page_cell places). Per fund: rows, rows with more than one fair-value context, the role
-- set of the row's contexts, and the shape of the first non-empty cell. Read-only.
with fvp as (
  select p.accession, p.row_index, p.cell_index, p.fact_id, p.context_id, f.value_numeric
  from stg_filed_fact_placement p
  join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
  where not p.in_hidden and p.row_index is not null and not coalesce(f.is_nil, false)
), drow as (
  select d.accession, d.row_index, d.table_index, s.schedule_seq, s.cik, s.report_date
  from stg_filed_document_row d join int_page_schedule s on s.accession = d.accession and s.table_index = d.table_index
), posrow as (
  select accession, row_index from int_page_position where placement_status = 'one_row'
  union select accession, row_index from int_name_corrected_page_cell where row_index is not null
), cand as (
  select d.*, count(distinct v.context_id) n_ctx, count(distinct v.cell_index) n_cells, count(distinct v.value_numeric) n_values,
    string_agg(distinct coalesce(sr.role, 'none') || '/' || coalesce(sr.role_rule::varchar, '-'), ',' order by coalesce(sr.role, 'none') || '/' || coalesce(sr.role_rule::varchar, '-')) roles
  from drow d join fvp v on v.accession = d.accession and v.row_index = d.row_index
  left join int_source_row sr on sr.accession = v.accession and sr.context_id = v.context_id
  where not exists (select 1 from posrow p where p.accession = d.accession and p.row_index = d.row_index)
  group by all
), first_cell as (
  select accession, row_index, arg_min(text, cell_index) txt from int_page_cell where text <> '' group by 1, 2
)
select c.cik, c.roles, n_ctx, n_cells > 1 as several_cells, n_values > 1 as several_values,
  case when fc.txt is null then '(none)'
    when regexp_full_match(fc.txt, '[-\x{2013}\x{2014}$%()\s]+') then 'empty_marker'
    when regexp_full_match(fc.txt, '(\(\s*[A-Za-z0-9]{1,3}\s*\)\s*)+') then 'footnote_mark'
    when regexp_full_match(fc.txt, '\(?[-+]?\$?\s*\d[\d,]*(\.\d+)?\)?\s*%\)?') then 'percent'
    when regexp_full_match(fc.txt, '\(?[-+]?\$?\s*\d[\d,]*(\.\d+)?\)?') then 'number'
    when regexp_matches(lower(fc.txt), '^total') then 'text_total' else 'text' end as first_shape, count(*) n_rows, count(distinct c.accession) filings
from cand c left join first_cell fc using (accession, row_index)
group by all order by 1, 2, 3, 4, 5, 6
