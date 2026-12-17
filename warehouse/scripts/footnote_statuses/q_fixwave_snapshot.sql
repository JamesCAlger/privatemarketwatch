select 'status_counts' as what, coalesce(commitment_status, 'null') || '/' || basis as k, count(*) as n, null as h from int_position_commitment_status group by 1, 2
union all
select 'status_hash', 'all', count(*), md5(string_agg(accession || '|' || context_id || '|' || coalesce(commitment_status, '') || '|' || coalesce(basis, ''), ',' order by accession, context_id)) from int_position_commitment_status
union all
select 'observation_field_hash', 'commitment_status', count(*), md5(string_agg(accession || '|' || context_id || '|' || coalesce(cast(value as varchar), '') || '|' || coalesce(reason, ''), ',' order by accession, context_id)) from int_observation_field where field = 'commitment_status'
union all
select 'company_rows', 'all', count(*), md5(string_agg(accession || '|' || company_key, ',' order by accession, company_key)) from int_commitment_company
union all
select 'finding_ids', 'all', count(*), md5(string_agg(finding_id, ',' order by finding_id)) from ledger_state where produced
order by 1, 2
