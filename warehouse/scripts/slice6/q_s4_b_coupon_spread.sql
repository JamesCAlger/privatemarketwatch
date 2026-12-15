-- Slice 6 S4 design, part B: the published positions whose spread is unresolved and whose row has no spread tag but a
-- PIK rate (pik_tag_only), by what decides or would decide the all-in rate on the same position: the signed R2a
-- (applied in int_field_classed), an unsigned candidate key (int_class_value_candidate), or nothing. Per fund.
-- Read-only.
with u as (
    select o.accession, o.context_id, o.cik
    from main.int_observation_field o
    where o.field = 'spread' and o.status_class = 'unresolved'
), sp as (
    select accession, context_id, any_value(value_filed) filter (where field = 'spread') as s_filed
    from main.int_field_corrected where field = 'spread' group by all
), a as (
    select accession, context_id, bool_or(applied and rule = 'R2a') as r2a
    from main.int_field_classed where field = 'interest_rate' group by all
), c as (
    select accession, context_id, string_agg(distinct rule, ';' order by rule) as keys
    from main.int_class_value_candidate where field = 'interest_rate' group by all
)
select u.cik
     , case when a.r2a then 'R2a signed, applied' when c.keys is not null then 'candidate ' || c.keys else 'no candidate' end as decides_rate
     , count(*) as positions
from u
left join sp using (accession, context_id)
left join a using (accession, context_id)
left join c using (accession, context_id)
where sp.s_filed is null
group by all
order by 1, 2
