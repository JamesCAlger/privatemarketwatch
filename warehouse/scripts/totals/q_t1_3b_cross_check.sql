-- Task T1, measurement 3b: the contexts q_t1_3_moved.sql would move that the cross-check would make unresolved (they
-- carry a term fact), and those whose fair-value facts carry no single number. Per fund, kind and the term concept(s)
-- carried (from concept_map, field other than fair_value, cost, pct_of_net_assets), with a sample context and its
-- values. Seed read from disk (run from warehouse/). Read-only.
with seed as (
    select axis, kind from read_csv('seeds/aggregate_axis.csv', header = true, all_varchar = true)
)
, ctx as (
    select s.accession, s.context_id, s.cik, s.report_date, cf.fair_value, cf.fair_value_fact_count, cf.has_term_fact
        , cf.term_fact_source
    from int_role_structure s
    join int_context_feature cf on cf.accession = s.accession and cf.context_id = s.context_id
    where s.role = 'not_schedule' and s.role_rule = 1
      and cf.is_filing_period_end and cf.fair_value_source = 'standard'
)
, mem as (
    select c.accession, c.context_id, sd.kind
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
    where (p.context_id is null and exists (select 1 from seed where kind = 'none')) or p.all_listed
)
, flagged as (
    select * from moved where has_term_fact or fair_value is null
)
, terms as (
    select f.accession, f.context_id
        , string_agg(distinct cm.field, ',' order by cm.field) filter (where cm.field not in ('fair_value', 'cost', 'pct_of_net_assets')) as term_fields
        , string_agg(distinct cast(x.value_numeric as varchar), ' / ') filter (where cm.field = 'fair_value') as fair_values
        , string_agg(distinct cast(x.decimals as varchar), ',') filter (where cm.field = 'fair_value') as fv_decimals
    from flagged f
    join stg_filed_fact x on x.accession = f.accession and x.context_id = f.context_id
    join concept_map cm on cm.concept_local = x.concept_local and x.concept_namespace glob cm.namespace_pattern
    group by 1, 2
)
select f.cik, f.kinds, f.has_term_fact, f.fair_value is null as fv_not_single, t.term_fields, f.term_fact_source
    , count(*) as contexts, count(distinct f.accession) as filings
    , min(f.report_date) as first_date, max(f.report_date) as last_date
    , min(f.accession || ' ' || f.context_id) as sample, min(t.fair_values) as sample_fair_values
    , min(t.fv_decimals) as sample_decimals
from flagged f left join terms t on t.accession = f.accession and t.context_id = f.context_id
group by all
order by 1, 2, 3
