-- T3 measurement (ruling R12): candidate rows whose context is not_schedule at the period end and carries an entity axis
-- (LegalEntity, nonconsolidated subsidiary, equity-method investee axes), per fund: in the filing's first schedule or a
-- later one, and whether the row's schedule holds a published position. Read-only.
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
), pub_sched as (
  select distinct p.accession, s.schedule_seq
  from int_page_position p join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
  where p.is_published and p.placement_status = 'one_row'
), ent as (
  select distinct accession, context_id from stg_filed_context_member
  where regexp_replace(axis, '^.*:', '') in ('LegalEntityAxis', 'InvestmentCompanyNonconsolidatedSubsidiaryAxis',
    'ScheduleOfEquityMethodInvestmentEquityMethodInvesteeNameAxis', 'EquityMethodInvestmentNonconsolidatedInvesteeAxis')
)
select d.cik, d.schedule_seq > 1 later_schedule, ps.accession is not null schedule_has_published, count(*) n_rows
from drow d join fvp v on v.accession = d.accession and v.row_index = d.row_index
join int_source_row sr on sr.accession = v.accession and sr.context_id = v.context_id and sr.role = 'not_schedule'
join stg_filed_context c on c.accession = v.accession and c.context_id = v.context_id and c.instant_date = d.report_date
semi join ent e on e.accession = v.accession and e.context_id = v.context_id
left join pub_sched ps on ps.accession = d.accession and ps.schedule_seq = d.schedule_seq
where not exists (select 1 from posrow p where p.accession = d.accession and p.row_index = d.row_index)
group by all order by 1, 2, 3
