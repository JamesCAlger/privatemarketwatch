-- Task T1, measurement 3: the contexts the role edit moves from not_schedule (rule 1) to aggregate, per fund and kind,
-- with fair value, computed BEFORE the change from the seed file itself (seeds/aggregate_axis.csv, read from disk; run
-- from warehouse/). The test is the one int_role_structure applies after the change: rule 1 context (no identifier
-- member, not a cash context), us-gaap investment fair value present (fair_value_source 'standard'), instant at the
-- filing's period end, every dimension on an axis of the seed of kind class, industry, affiliation or issuer (local
-- name; kind excluded rows do not count), or no dimension when the seed has kind none. Run before the change; after
-- the change role_rule 1 holds only the contexts that stay, so the after count is q_t1_2_role_counts.sql rule 10. kind: the seed kinds of its axes, sorted and joined with '+'. Also: contexts that carry a term fact (the
-- cross-check would make them unresolved) and contexts whose fair-value facts carry no single number.
-- Read-only.
with seed as (
    select axis, kind from read_csv('seeds/aggregate_axis.csv', header = true, all_varchar = true)
)
, ctx as (
    select s.accession, s.context_id, s.cik, s.report_date, cf.fair_value, cf.has_term_fact
    from int_role_structure s
    join int_context_feature cf on cf.accession = s.accession and cf.context_id = s.context_id
    where s.role = 'not_schedule' and s.role_rule = 1
      and cf.is_filing_period_end and cf.fair_value_source = 'standard'
)
, mem as (
    select c.accession, c.context_id, regexp_replace(m.axis, '^.*:', '') as axis_local, sd.kind
    from ctx c
    join stg_filed_context_member m on m.accession = c.accession and m.context_id = c.context_id
    left join seed sd on sd.axis = regexp_replace(m.axis, '^.*:', '') and sd.kind in ('class', 'industry', 'affiliation', 'issuer')
)
, per_ctx as (
    select accession, context_id, bool_and(kind is not null) as all_listed
        , string_agg(distinct kind, '+' order by kind) as kinds
    from mem group by 1, 2
)
, moved as (
    select c.*, coalesce(p.kinds, 'none') as kinds
    from ctx c left join per_ctx p on p.accession = c.accession and p.context_id = c.context_id
    where (p.context_id is null and exists (select 1 from seed where kind = 'none'))
       or p.all_listed
)
select cik, kinds, count(*) as contexts, count(distinct accession) as filings
    , round(sum(fair_value) / 1e6, 3) as fair_value_musd
    , count(*) filter (where has_term_fact) as with_term_fact
    , count(*) filter (where fair_value is null) as fair_value_not_single
from moved
group by all
order by cik, contexts desc
