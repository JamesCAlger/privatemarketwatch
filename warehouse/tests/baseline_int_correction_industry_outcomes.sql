-- Text slice I task I6 (2026-12-07): the outcomes of the industry corrections (extracted_industry, step industry) by store, fund and
-- outcome|reason, each against its own ceiling in var industry_correction_outcome_max (store -> cik -> "outcome|reason" -> count). A
-- combination with no entry has ceiling 0, so a new outcome, a new fund or an industry correction that is deferred again is listed.
-- Measured 2026-12-07 (scripts/text/q_i6_1_outcomes.sql, baseline section 14). Each row returned is one combination over its ceiling.
-- A rise is a new correction or a changed read to look at; a fall is not a failure (a correction the read now reproduces moves from
-- held_for_owner to reproduced_by_read). A baseline test: the ceilings are measured on the five funds' real data (not run in the CI
-- fixture). Severity warn, as the class and name counterparts (ruling 48): it hangs on int_correction_application, which the amounts
-- and names layers read; as an error a new industry correction in a production store would skip them in a dbt build.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values
    {%- set rows = [] -%}
    {%- for store, ciks in var('industry_correction_outcome_max').items() -%}
    {%- for cik, keys in ciks.items() -%}
    {%- for key, n in keys.items() -%}
    {%- do rows.append("('" ~ store ~ "', '" ~ cik ~ "', '" ~ key ~ "', " ~ n ~ ")") -%}
    {%- endfor -%}{%- endfor -%}{%- endfor %}
    {{ rows | join(', ') }}
    ) t(store, cik, outcome_key, max_rows)
)

, counted as (
    select store, cik, outcome || '|' || coalesce(reason, '') as outcome_key, count(*) as n
    from {{ ref('int_correction_application') }}
    where field = 'extracted_industry'
    group by 1, 2, 3
)

select c.store, c.cik, c.outcome_key, c.n, coalesce(x.max_rows, 0) as max_rows
from counted c
left join ceiling x on x.store = c.store and x.cik = c.cik and x.outcome_key = c.outcome_key
where c.n > coalesce(x.max_rows, 0)
