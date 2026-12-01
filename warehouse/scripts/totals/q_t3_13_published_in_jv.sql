-- T3 fix round 1: the published position(s) printed inside the schedule that ruling 14 now counts as the fund's (the
-- one filing of q_t3_12_moved_entity.sql): role, rule, scope, cash flag, label, members, printed first cell. Read-only.
select p.accession, p.context_id, p.row_index, p.table_index, sr.role, sr.role_rule, sr.rule_id, sr.scope, sr.is_cash, sr.is_published,
  cf.identifier_label, (select string_agg(regexp_replace(axis, '^.*:', '') || '=' || regexp_replace(member, '^.*:', ''), ', ')
     from stg_filed_context_member m where m.accession = p.accession and m.context_id = p.context_id) members,
  (select arg_min(text, cell_index) from int_page_cell c where c.accession = p.accession and c.row_index = p.row_index and c.text <> '') first_cell
from int_page_position p
join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
join int_source_row sr on sr.accession = p.accession and sr.context_id = p.context_id
left join int_context_feature cf on cf.accession = p.accession and cf.context_id = p.context_id
where p.accession = '0001803498-25-000081' and s.schedule_seq = 3 and p.is_published
