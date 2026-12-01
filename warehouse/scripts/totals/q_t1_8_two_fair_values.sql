-- Task T1, open item for T2 (controller ruling R0b): the rule 10 aggregates whose fair-value facts carry two different
-- numbers. Per context: fund, accession, report date, context, kind, the distinct values with their decimals. T1 picks
-- no value. Read-only.
select s.cik, s.accession, s.report_date, s.context_id
    , regexp_extract(s.reason, 'aggregate kind ([a-z+]+)', 1) as kinds
    , string_agg(distinct cast(f.value_numeric as varchar) || ' (decimals ' || coalesce(cast(f.decimals as varchar), '-') || ')', '; ') as fair_values
from int_source_row s
join int_context_feature cf on cf.accession = s.accession and cf.context_id = s.context_id
join stg_filed_fact f on f.accession = s.accession and f.context_id = s.context_id
join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
where s.role_rule = 10 and cf.fair_value is null
group by all
order by 1, 3, 4
