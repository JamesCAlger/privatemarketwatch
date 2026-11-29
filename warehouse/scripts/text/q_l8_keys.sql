-- Text slice L task L8 (2026-11-28): the name corrections (issuer_name, instrument_description) by store, key form and
-- today's outcome in int_correction_application. Read-only.
select c.store, c.field
    , case when c.context_id is not null then 'context'
           when c.row_id is not null then 'row_id'
           when c.identifier is not null then 'identifier_text'
           else 'none' end as key_form
    , c.accession is not null as has_accession
    , c.report_date is not null as has_report_date
    , a.key_resolution, a.outcome, a.reason
    , count(distinct c.correction_id) as corrections, count(*) as target_rows
from stg_correction c
left join int_correction_application a using (correction_id)
where c.field in ('issuer_name', 'instrument_description')
group by all
order by 1, 2, 3, 4, 5, 6
