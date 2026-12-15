-- Slice 6 S4a build: the spread_with_pik positions whose spread or PIK row carries a correction: every rate row. Read-only.
with u as (
    select accession, context_id from int_observation_field where field = 'spread' and status_class = 'unresolved'
), k as (
    select distinct f.accession, f.context_id from int_field_corrected f semi join u using (accession, context_id)
    where f.field in ('spread', 'pik_rate') and f.correction_id is not null and f.cik = '0001837532'
)
select f.accession, f.context_id, f.report_date, f.field, f.value_filed, f.value_normalised, f.value, f.action, f.rule_id, f.status
     , f.reason, f.correction_id
from int_field_corrected f semi join k using (accession, context_id)
where f.field in ('spread', 'pik_rate', 'interest_rate')
order by 1, 2, 4
