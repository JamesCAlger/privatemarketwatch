-- Task T1, measurement 1: every axis on the contexts rule 1 sends to not_schedule (no investment identifier member,
-- not a cash context) that are at the filing's period end and carry the investment fair-value fact (the concept_map
-- row of field fair_value, us-gaap; int_context_feature fair_value_source 'standard'). Per fund and axis: contexts,
-- filings, contexts where the axis is the only dimension, a sample member, a sample of the other axes beside it.
-- Contexts with no dimension at all are listed as axis '(none)'. All selected filings (role reads only; reads no block).
-- Read-only: select only.
with ctx as (
    select s.accession, s.context_id, s.cik
    from int_role_structure s
    join int_context_feature cf on cf.accession = s.accession and cf.context_id = s.context_id
    where s.role = 'not_schedule' and s.role_rule = 1
      and cf.is_filing_period_end and cf.fair_value_source = 'standard'
)
, mem as (
    select c.cik, c.accession, c.context_id, regexp_replace(m.axis, '^.*:', '') as axis_local, m.axis, m.member
        , count(*) over (partition by c.accession, c.context_id) as n_dims
    from ctx c
    join stg_filed_context_member m on m.accession = c.accession and m.context_id = c.context_id
)
, others as (
    select a.cik, a.axis_local, string_agg(distinct b.axis_local, ' | ') as other_axes
    from mem a join mem b on b.accession = a.accession and b.context_id = a.context_id and b.axis_local <> a.axis_local
    group by 1, 2
)
select m.cik, m.axis_local, count(distinct m.accession || m.context_id) as contexts
    , count(distinct m.accession) as filings
    , count(distinct m.accession || m.context_id) filter (where m.n_dims = 1) as alone
    , min(m.axis) as sample_axis, min(m.member) as sample_member
    , any_value(o.other_axes) as other_axes
from mem m left join others o on o.cik = m.cik and o.axis_local = m.axis_local
group by 1, 2
union all
select c.cik, '(none)', count(*), count(distinct c.accession), count(*), null, null, null
from ctx c anti join stg_filed_context_member m on m.accession = c.accession and m.context_id = c.context_id
group by 1
order by 1, 3 desc
