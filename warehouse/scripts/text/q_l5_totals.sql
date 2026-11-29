-- Text slice L task L5: totals (positions, held rows, findings, positions with no issuer, duplicate keys). Read-only.
select 'positions' as k, count(distinct accession || context_id) as n from int_page_name_cell
union all select 'held', count(*) from int_text_name_held
union all select 'held_issuer', count(*) from int_text_name_held where part = 'issuer'
union all select 'held_instrument', count(*) from int_text_name_held where part = 'instrument_text'
union all select 'findings', count(*) from int_text_name_finding
union all select 'finding_positions_rows', sum(positions) from int_text_name_finding
union all select 'issuer_no_value', count(*) from int_page_name_cell p where not exists
  (select 1 from int_text_name_read r where r.accession = p.accession and r.context_id = p.context_id and r.part = 'issuer')
union all select 'dup_keys', count(*) from (select accession, context_id, part, coalesce(level, -1) from int_text_name_read group by 1,2,3,4 having count(*) > 1)
union all select 'finding_id_dup', count(*) - count(distinct finding_id) from int_text_name_finding
union all select 'in_two_findings', count(*) from (select accession, context_id, part from int_text_name_held group by 1,2,3 having count(*) > 1);
