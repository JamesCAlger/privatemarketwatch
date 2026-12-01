-- Totals slice T2 fix round 1 (invariant, error): among aggregates with twin_of null, (accession, block_key) is unique,
-- so no total can be summed twice by a later model (T6). It also catches a context filed twice with the same members
-- (not a twin: no member differs). Measured 0 on 2026-11-30 (scripts/totals/q_t2_9_block_key_dup.sql).
select accession, block_key, count(*) as n, string_agg(context_id, ', ' order by context_id) as contexts
from {{ ref('int_aggregate') }}
where twin_of is null
group by 1, 2
having count(*) > 1
