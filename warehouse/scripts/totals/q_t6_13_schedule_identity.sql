-- T6 fix round 1: what identifies a block's schedule across a re-filing. Per fund and schedule ordinal: blocks, whether
-- the schedule prints a published position (fund's own schedule), and the entity members (seed aggregate_axis.entity_axis)
-- on the blocks' contexts and on the schedule's positions' contexts. Read-only. Run from warehouse/.
with ent_axis as (select axis from aggregate_axis where entity_axis)
, ctx_entity as (
    select m.accession, m.context_id
        , string_agg(distinct regexp_replace(m.member, '^.*:', ''), '+') as entity_member
    from stg_filed_context_member m
    join ent_axis e on regexp_replace(m.axis, '^.*:', '') = e.axis
    group by 1, 2
)
, sched_pub as (
    select p.accession, s.schedule_seq, bool_or(p.is_published) as has_published
        , string_agg(distinct ce.entity_member, ',') as position_entities
    from int_page_position p
    join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
    left join ctx_entity ce on ce.accession = p.accession and ce.context_id = p.context_id
    where p.placement_status = 'one_row'
    group by 1, 2
)
select c.cik, c.schedule_seq, coalesce(sp.has_published, false) as has_published
    , count(*) as blocks, count(distinct c.accession) as filings
    , count(*) filter (where ce.entity_member is not null) as blocks_with_entity
    , string_agg(distinct ce.entity_member, ',')[1:80] as block_entities
    , string_agg(distinct sp.position_entities, ',')[1:80] as position_entities
from int_block_check c
left join ctx_entity ce on ce.accession = c.accession and ce.context_id = c.context_id
left join sched_pub sp on sp.accession = c.accession and sp.schedule_seq = c.schedule_seq
group by all
order by 1, 2, 3
