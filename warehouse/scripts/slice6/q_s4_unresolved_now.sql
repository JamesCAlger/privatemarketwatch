-- Slice 6 S4 design: every unresolved value of int_observation_field today, per field, status and reason, per fund.
-- Read-only.
select field, status, reason, cik, count(*) as n_values
from main.int_observation_field
where status_class = 'unresolved'
group by all
order by field, status, reason, cik
