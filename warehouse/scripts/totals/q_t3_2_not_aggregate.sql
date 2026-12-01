-- T3 measurement (before the model): the candidates of q_t3_1 whose fair-value context is not aggregate. Per fund, role,
-- axis set of the context (local names), schedule (1 = the filing's first schedule) and whether the first cell starts
-- with 'total': rows, filings, dates, three example first cells and context labels. Read-only.
with fvp as (
  select p.accession, p.row_index, p.context_id
  from stg_filed_fact_placement p
  join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
  where not p.in_hidden and p.row_index is not null and not coalesce(f.is_nil, false)
), drow as (
  select d.accession, d.row_index, s.schedule_seq, s.cik, s.report_date
  from stg_filed_document_row d join int_page_schedule s on s.accession = d.accession and s.table_index = d.table_index
), posrow as (
  select accession, row_index from int_page_position where placement_status = 'one_row'
  union select accession, row_index from int_name_corrected_page_cell where row_index is not null
), ax as (
  select accession, context_id, string_agg(regexp_replace(axis, '^.*:', ''), '+' order by axis) axes
  from stg_filed_context_member group by 1, 2
), first_cell as (
  select accession, row_index, arg_min(text, cell_index) txt from int_page_cell where text <> '' group by 1, 2
), c as (
  select d.*, v.context_id, sr.role, sr.role_rule, coalesce(ax.axes, '(none)') axes, fc.txt, cf.identifier_label,
    ctx.instant_date
  from drow d join fvp v on v.accession = d.accession and v.row_index = d.row_index
  left join int_source_row sr on sr.accession = v.accession and sr.context_id = v.context_id
  left join ax on ax.accession = v.accession and ax.context_id = v.context_id
  left join first_cell fc on fc.accession = d.accession and fc.row_index = d.row_index
  left join int_context_feature cf on cf.accession = v.accession and cf.context_id = v.context_id
  left join stg_filed_context ctx on ctx.accession = v.accession and ctx.context_id = v.context_id
  where not exists (select 1 from posrow p where p.accession = d.accession and p.row_index = d.row_index)
    and coalesce(sr.role, 'none') <> 'aggregate'
)
select cik, role, role_rule, axes, schedule_seq > 1 as later_schedule, regexp_matches(lower(coalesce(txt, '')), '^total') label_total,
  instant_date = report_date as at_period_end,
  count(*) n_rows, count(distinct accession) filings, min(report_date) first_date, max(report_date) last_date,
  list(txt order by accession, row_index)[1:3] first_cells, list(identifier_label order by accession, row_index)[1:2] labels
from c group by all order by cik, role, n_rows desc
