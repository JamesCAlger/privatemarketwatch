-- Slice 6 S4a build: published spread rows of int_field_corrected that are unresolved, by fund, action, rule id, status and
-- reason, with the observation status. Read-only.
select f.cik, f.action, f.rule_id, f.status, f.reason, o.status as obs_status, o.reason as obs_reason, count(*) as n
from int_field_corrected f
join int_observation_field o on o.accession = f.accession and o.context_id = f.context_id and o.field = f.field
where f.field = 'spread' and o.status_class = 'unresolved'
group by all
order by 1, 2, 3
