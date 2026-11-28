-- Text slice L task L8: the agent-store name corrections: which key they carry. Read-only.
select c.field, c.cik, c.report_date, c.accession, c.context_id is not null as has_context, c.identifier is not null as has_identifier
    , c.row_id is not null as has_row_id, c.kind, count(*) as n
    , min(substr(c.identifier, 1, 60)) as sample_identifier
from stg_correction c
where c.store = 'agent_investigate_rules'
group by all order by all
