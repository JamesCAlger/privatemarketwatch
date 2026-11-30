-- Task T2 (ruling R4): for the finer_precision aggregates, the decimals of every fair-value fact on the context (which
-- precision pairs occur, how many contexts). Read-only.
with f as (
    select a.cik, a.accession, a.context_id
        , string_agg(distinct coalesce(x.decimals, '-'), ',' order by coalesce(x.decimals, '-')) as decimals_set
        , count(*) as facts
    from int_aggregate a
    join stg_filed_fact x on x.accession = a.accession and x.context_id = a.context_id
    join concept_map cm on cm.field = 'fair_value' and cm.concept_local = x.concept_local and x.concept_namespace glob cm.namespace_pattern
    where a.fair_value_status = 'finer_precision'
    group by 1, 2, 3
)
select cik, decimals_set, facts, count(*) as contexts from f group by all order by 1, 2, 3
