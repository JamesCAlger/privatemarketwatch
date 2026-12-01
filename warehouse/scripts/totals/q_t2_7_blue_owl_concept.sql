-- Task T2, item 2: the filer term concept on the fund totals (level total) that carry a filer term fact: the fund rule
-- (stg_reading_rule concept_is_term_fact) that reads it, the concept as filed, and its value next to the total's fair
-- value, per filing. Read-only.
select a.cik, a.report_date, a.accession, a.context_id, a.fair_value
    , r.rule_id, r.action, r.sel_concept_namespace, r.evidence
    , f.concept, f.concept_namespace, f.value_numeric, f.decimals, f.unit_id, f.is_nil
from int_aggregate a
join stg_filed_fact f on f.accession = a.accession and f.context_id = a.context_id
join stg_reading_rule r
    on r.action = 'concept_is_term_fact' and r.cik = a.cik
    and f.concept_namespace glob r.sel_concept_namespace and r.sel_concept_local = f.concept_local
    and (r.sel_accession is null or r.sel_accession = f.accession)
    and (r.valid_from is null or r.valid_from <= a.report_date)
    and (r.valid_to is null or r.valid_to >= a.report_date)
where a.level = 'total'
order by a.cik, a.report_date
