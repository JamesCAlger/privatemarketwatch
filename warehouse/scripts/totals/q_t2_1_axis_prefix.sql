-- Task T2 (T1 review minor 1): axes of a seed aggregate_axis local name filed under a prefix other than us-gaap or
-- us-gaap-supplement, on every filed context, and how many rule 10 contexts carry one. Expected 0 rule 10 contexts:
-- restricting rule 10 to the standard prefixes moves no context. Also the rule 10 count per fund. Read-only.
with seed as (select axis, kind from aggregate_axis where kind in ('class', 'industry', 'affiliation', 'issuer'))
, odd as (
    select m.accession, m.context_id, m.axis
    from stg_filed_context_member m
    join seed s on s.axis = regexp_replace(m.axis, '^.*:', '')
    where regexp_replace(m.axis, ':.*$', '') not in ('us-gaap', 'us-gaap-supplement')
)
select 'odd prefix axes, all contexts' as what, null as cik, count(*) as n from odd
union all
select 'rule 10 contexts with an odd prefix axis', null, count(*)
from int_source_row s semi join odd o on o.accession = s.accession and o.context_id = s.context_id
where s.role_rule = 10
union all
select 'rule 10 contexts', cik, count(*) from int_source_row where role_rule = 10 group by cik
order by 1, 2
