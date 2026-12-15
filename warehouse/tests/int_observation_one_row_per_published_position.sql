-- Slice 6 S2 (2026-12-14; spec 2.8): int_observation and wh_fact_observation hold exactly one row per published position
-- (int_row_corrected is_published) and no row for any other context. Returns one row per problem. Error, ceiling 0.
with published as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, wide as (
    select accession, context_id, count(*) as n from {{ ref('int_observation') }} group by 1, 2
)

, mart as (
    select accession_number as accession, src_context_id as context_id, count(*) as n
    from {{ ref('wh_fact_observation') }}
    group by 1, 2
)

select 'int_observation: published position with no row' as problem, p.accession, p.context_id
from published p anti join wide w on w.accession = p.accession and w.context_id = p.context_id
union all
select 'int_observation: row that is not a published position', w.accession, w.context_id
from wide w anti join published p on p.accession = w.accession and p.context_id = w.context_id
union all
select 'int_observation: more than one row', accession, context_id from wide where n > 1
union all
select 'wh_fact_observation: published position with no row', p.accession, p.context_id
from published p anti join mart m on m.accession = p.accession and m.context_id = p.context_id
union all
select 'wh_fact_observation: row that is not a published position', m.accession, m.context_id
from mart m anti join published p on p.accession = m.accession and p.context_id = m.context_id
union all
select 'wh_fact_observation: more than one row', accession, context_id from mart where n > 1
