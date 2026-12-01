-- T3 fix round 1 (controller ruling 14): the entity-axis totals that sit in a later schedule holding a published position
-- (now context_not_aggregate): per filing and schedule, their rows and tables, the published positions' rows and tables
-- in that schedule, the entity members, three labels. Read-only.
with moved as (
  select t.* from int_page_total_row t
  where t.status = 'context_not_aggregate' and t.schedule_seq > 1
), pub as (
  select p.accession, s.schedule_seq, count(*) n_pub, min(p.row_index) first_pub_row, max(p.row_index) last_pub_row,
    list(distinct p.table_index order by p.table_index) pub_tables
  from int_page_position p join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
  where p.is_published and p.placement_status = 'one_row' group by 1, 2
), mem as (
  select accession, context_id, string_agg(distinct regexp_replace(member, '^.*:', ''), ',') members
  from stg_filed_context_member where axis like '%LegalEntityAxis' group by 1, 2
)
select m.cik, m.report_date, m.accession, m.schedule_seq, count(*) n_rows, min(m.row_index) first_row, max(m.row_index) last_row,
  list(distinct m.table_index order by m.table_index) total_tables, any_value(p.n_pub) n_pub, any_value(p.first_pub_row) first_pub_row,
  any_value(p.last_pub_row) last_pub_row, any_value(p.pub_tables) pub_tables, string_agg(distinct mm.members, ' | ') entity_members,
  list(m.printed_label order by m.row_index) filter (where m.printed_label is not null) labels
from moved m left join pub p on p.accession = m.accession and p.schedule_seq = m.schedule_seq
left join mem mm on mm.accession = m.accession and mm.context_id = m.context_id
group by all order by 1, 2
