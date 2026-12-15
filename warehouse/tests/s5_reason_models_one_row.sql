-- Slice 6 S4/S5 (2026-12-14): the grain of the reason models. int_reason_fact has one row per published position of
-- int_observation and no other; int_absent_rate_group one row per position and field; int_absent_rate_detail likewise. Returns one row
-- per problem. Ceiling 0, error.
select 'fact row twice' as problem, accession, context_id, null as field
from {{ ref('int_reason_fact') }}
group by accession, context_id
having count(*) > 1
union all
select 'published position with no fact row', o.accession, o.context_id, null
from {{ ref('int_observation') }} o
anti join {{ ref('int_reason_fact') }} f on f.accession = o.accession and f.context_id = o.context_id
union all
select 'fact row for no published position', f.accession, f.context_id, null
from {{ ref('int_reason_fact') }} f
anti join {{ ref('int_observation') }} o on o.accession = f.accession and o.context_id = f.context_id
union all
select 'absent detail row twice', accession, context_id, field
from {{ ref('int_absent_rate_detail') }}
group by accession, context_id, field
having count(*) > 1
