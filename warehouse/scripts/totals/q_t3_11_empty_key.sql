-- T3 records: findings whose identifier label has no letter or digit (fix round 1: the key falls through to the members),
-- and any key that is empty or ends with ':' (must be none). Read-only.
select f.finding_id, f.cik, f.report_date, f.finding_key, f.example_rows, cf.identifier_label
from int_page_total_row_finding f
join int_page_total_row t on t.accession || '|' || cast(t.row_index as varchar) || '|' || t.context_id = f.example_rows[1]
left join int_context_feature cf on cf.accession = t.accession and cf.context_id = t.context_id
where not regexp_matches(coalesce(cf.identifier_label, 'x'), '[A-Za-z0-9]') or f.finding_key like '%:' or f.finding_key = ''
