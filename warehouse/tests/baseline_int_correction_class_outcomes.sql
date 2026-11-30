-- Text slice C task C10: the outcomes of the class corrections (asset_category, instrument_type, lien_position, issuer_category,
-- index_classification, asset_class, exposure_type) by field, store, fund and outcome|reason, each against its own ceiling in var
-- class_correction_outcome_max (field -> store -> cik -> "outcome|reason" -> count). A combination with no entry has ceiling 0, so a new
-- outcome, a new fund or a class correction that is deferred again is listed (a warning since the final fix wave, below). Measured 2026-11-29 (scripts/text/q_c10_7_outcomes.sql,
-- baseline section C10). Each row returned is one combination over its ceiling. A rise is a new correction or a changed read to look at; a
-- fall is not a failure (a correction the read now reproduces moves from applied to no_op reproduced_by_read). A baseline test: the
-- ceilings are measured on the five funds' real data (not run in the CI fixture).
-- Final fix wave (ruling 48, replaces part of ruling 44): severity WARN, ceilings unchanged. The test hangs on int_correction_application,
-- which int_field_corrected, int_name_corrected, cmp_amount and cmp_rate read; as an error, a new class correction in a production store
-- would skip the amounts and names layers in a dbt build. A warning lists it without stopping them.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values
    {%- set rows = [] -%}
    {%- for field, stores in var('class_correction_outcome_max').items() -%}
    {%- for store, ciks in stores.items() -%}
    {%- for cik, keys in ciks.items() -%}
    {%- for key, n in keys.items() -%}
    {%- do rows.append("('" ~ field ~ "', '" ~ store ~ "', '" ~ cik ~ "', '" ~ key ~ "', " ~ n ~ ")") -%}
    {%- endfor -%}{%- endfor -%}{%- endfor -%}{%- endfor %}
    {{ rows | join(', ') }}
    ) t(field, store, cik, outcome_key, max_rows)
)

, counted as (
    select field, store, cik, outcome || '|' || coalesce(reason, '') as outcome_key, count(*) as n
    from {{ ref('int_correction_application') }}
    where step = 'class'
    group by 1, 2, 3, 4
)

select c.field, c.store, c.cik, c.outcome_key, c.n, coalesce(x.max_rows, 0) as max_rows
from counted c
left join ceiling x
    on x.field = c.field and x.store = c.store and x.cik = c.cik and x.outcome_key = c.outcome_key
where c.n > coalesce(x.max_rows, 0)
