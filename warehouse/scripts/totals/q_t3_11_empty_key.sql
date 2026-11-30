-- T3 records: findings whose key text is empty after normalising, with the context's identifier label. Read-only.
select f.finding_id, f.cik, f.report_date, f.finding_key, f.example_rows, cf.identifier_label
from int_page_total_row_finding f
join int_page_total_row t on t.accession || '|' || cast(t.row_index as varchar) || '|' || t.context_id = f.example_rows[1]
left join int_context_feature cf on cf.accession = t.accession and cf.context_id = t.context_id
where f.finding_key in ('identifier:', 'label:', 'members:', 'context')
