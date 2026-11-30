-- T6 diagnostic: the shape of int_block before the check is built. Read-only. Run from warehouse/.
-- k1 blocks; k2 distinct (cik, report_date, schedule_seq, block_key) (the finding id parts); k3 (cik, report_date) with
-- more than one accession among blocks; k4 no_membership blocks that have an opening row; k5 determined blocks whose
-- members carry no counted value (status not normalised or corrected) at all; k6 members with no counted value
-- (positions); k7 blocks with no printing unit; k8 determined blocks whose members have no counted value, published or
-- not, split; k9 blocks of a no-dimension aggregate (kinds = ['none'] or empty) per fund.
with unit as (
    select p.accession, p.row_index, p.context_id
        , max(power(10, coalesce(try_cast(p.scale as integer), 0))
            * power(10, -coalesce(length(regexp_extract(p.displayed_text, '\.(\d+)', 1)), 0))) as printing_unit
    from stg_filed_fact_placement p
    join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
    join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local
        and f.concept_namespace glob cm.namespace_pattern
    where not p.in_hidden and p.row_index is not null
    group by 1, 2, 3
)
, pv as (
    select accession, context_id, case when status in ('normalised', 'corrected') then value end as fv, status
    from int_field_corrected where field = 'fair_value'
)
, mv as (
    select m.accession, m.row_index, count(*) as members
        , count(*) filter (where m.member_kind = 'position' and pv.fv is null) as no_value
        , count(*) filter (where m.member_kind = 'position' and pv.fv is null and m.is_published) as no_value_pub
    from int_block_member m
    left join pv on pv.accession = m.accession and pv.context_id = m.member_context_id
    group by 1, 2
)
select 'k1' as k, count(*)::varchar as v from int_block
union all select 'k2', count(*)::varchar from (select distinct cik, report_date, schedule_seq, block_key from int_block)
union all select 'k3', count(*)::varchar from (select cik, report_date from int_block group by 1, 2 having count(distinct accession) > 1)
union all select 'k4 ' || coalesce(b.open_row_index::varchar is not null, false)::varchar, count(*)::varchar
    from int_block b where membership_status = 'no_membership' group by 1
union all select 'k5', count(*)::varchar from int_block b join mv on mv.accession = b.accession and mv.row_index = b.row_index
    where b.membership_status = 'determined' and mv.no_value = mv.members
union all select 'k6 ' || b.cik, sum(mv.no_value)::varchar || ' pub ' || sum(mv.no_value_pub)::varchar
    from int_block b join mv on mv.accession = b.accession and mv.row_index = b.row_index group by b.cik
union all select 'k7', count(*)::varchar from int_block b
    left join unit u on u.accession = b.accession and u.row_index = b.row_index and u.context_id = b.context_id
    where u.printing_unit is null
union all select 'k9 ' || b.cik || ' ' || coalesce(array_to_string(a.kinds, '+'), '-') || ' ' || b.level || ' s' || b.schedule_seq::varchar,
    count(*)::varchar || ' rows in ' || count(distinct b.accession)::varchar || ' filings'
    from int_block b join int_aggregate a on a.accession = b.accession and a.context_id = b.context_id
    where a.kinds = ['none'] or len(coalesce(a.members, [])) = 0 and a.recognised_by = 'tag'
    group by 1
order by 1
