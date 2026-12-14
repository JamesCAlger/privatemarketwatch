-- Slice 6 S2 (2026-12-14): seed observation_status has one class per (source_model, status). Returns each pair listed twice. Error.
select source_model, status, count(*) as n
from {{ ref('observation_status') }}
group by 1, 2
having count(*) > 1
