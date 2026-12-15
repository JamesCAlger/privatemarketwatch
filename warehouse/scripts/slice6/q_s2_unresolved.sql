-- Slice 6 S2: positions of int_observation whose fields_unresolved is not empty, per fund, and how often each field is in the list.
-- Read-only.
select 'per fund' as part, cik as key, count(*) as positions, count(*) filter (where len(fields_unresolved) > 0) as with_unresolved
from int_observation group by 2
union all
select 'all', 'all', count(*), count(*) filter (where len(fields_unresolved) > 0) from int_observation
union all
select 'per field', f.field, count(*), null
from int_observation, unnest(fields_unresolved) as f(field)
group by 2
order by 1, 2
