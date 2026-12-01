-- Task T1, after the build: rule 10 aggregates per fund and kind (the kinds are in the reason text, after
-- 'aggregate kind '), with filings, fair value (USD millions; null where the facts carry two numbers), contexts with a
-- term fact and contexts whose fair-value facts carry no single number. Read-only.
select s.cik, regexp_extract(s.reason, 'aggregate kind ([a-z+]+)', 1) as kinds, count(*) as contexts
    , count(distinct s.accession) as filings, round(sum(cf.fair_value) / 1e6, 3) as fair_value_musd
    , count(*) filter (where cf.has_term_fact) as with_term_fact
    , count(*) filter (where cf.fair_value is null) as fair_value_not_single
from int_source_row s
join int_context_feature cf on cf.accession = s.accession and cf.context_id = s.context_id
where s.role_rule = 10
group by all
order by 1, 3 desc
