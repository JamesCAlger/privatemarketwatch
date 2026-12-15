-- Slice 6 S4p: the filed facts (stg_filed_fact, the warehouse's own parse of the filing) on the context of the one published position
-- whose interest rate is values_differ (two filed values of one concept). Read-only.
select f.context_id, f.fact_id, f.concept_local, f.value_numeric, f.value_text, f.unit_id, f.decimals
from stg_filed_fact f
where (f.accession, f.context_id) in (select distinct accession, context_id from int_observation_field where reason = 'values_differ')
order by f.concept_local, f.fact_id
