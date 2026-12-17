select s.cik, s.basis, s.commitment_status, count(*) as n, round(sum(o.fair_value) / 1e6, 1) as fair_value_m
from int_position_commitment_status s
join int_observation o on o.accession = s.accession and o.context_id = s.context_id
where s.basis is not null
group by all order by 1, 2
