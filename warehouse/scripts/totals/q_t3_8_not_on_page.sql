-- T3 records (the reverse, a count only): aggregates of rule 10 that are on no printed total row of int_page_total_row,
-- per fund: whether a fair-value fact of theirs is placed visibly on a row of a table that is not a schedule table (a
-- note table), only hidden, or not placed at all. Read-only.
with on_row as (select distinct accession, context_id from int_page_total_row),
pl as (
  select p.accession, p.context_id,
    bool_or(not p.in_hidden and p.row_index is not null and s.table_index is not null) visible_schedule,
    bool_or(not p.in_hidden and p.row_index is not null and s.table_index is null) visible_other,
    bool_or(p.in_hidden) hidden
  from stg_filed_fact_placement p
  join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
  left join stg_filed_document_row d on d.accession = p.accession and d.row_index = p.row_index
  left join int_page_schedule s on s.accession = d.accession and s.table_index = d.table_index
  group by 1, 2
)
select a.cik,
  count(*) rule_10,
  count(*) filter (where o.context_id is not null) on_total_row,
  count(*) filter (where o.context_id is null and pl.visible_schedule) visible_schedule_not_total_row,
  count(*) filter (where o.context_id is null and not coalesce(pl.visible_schedule, false) and pl.visible_other) note_table_only,
  count(*) filter (where o.context_id is null and not coalesce(pl.visible_schedule, false) and not coalesce(pl.visible_other, false) and pl.hidden) hidden_only,
  count(*) filter (where o.context_id is null and pl.context_id is null) not_placed
from int_aggregate a
left join on_row o on o.accession = a.accession and o.context_id = a.context_id
left join pl on pl.accession = a.accession and pl.context_id = a.context_id
where a.role_rule = 10
group by all order by 1
