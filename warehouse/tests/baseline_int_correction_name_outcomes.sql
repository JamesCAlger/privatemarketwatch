-- Text slice L task L8: the outcomes of the name corrections (issuer_name, instrument_description) by field, store, fund and
-- outcome|reason, each against its own ceiling in var name_correction_outcome_max (field -> store -> cik -> "outcome|reason" ->
-- count). A combination with no entry has ceiling 0, so a new outcome, a new fund or a name correction that is deferred again fails
-- the build (deferred field_not_held has no entry: ceiling 0). Measured 2026-11-28 (scripts/text/q_l8_outcomes.sql, baseline section
-- 8). Each row returned is one combination over its ceiling. A rise is a new correction or a changed read to look at; a fall is not
-- a failure (a retired correction moves from applied to no_op reproduced_by_read). A baseline test: the ceilings are measured on the
-- five funds' real data (not run in the CI fixture).
with ceiling as (
    select * from (values
    {%- set rows = [] -%}
    {%- for field, stores in var('name_correction_outcome_max').items() -%}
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
    where field in ('issuer_name', 'instrument_description')
    group by 1, 2, 3, 4
)

select c.field, c.store, c.cik, c.outcome_key, c.n, coalesce(x.max_rows, 0) as max_rows
from counted c
left join ceiling x
    on x.field = c.field and x.store = c.store and x.cik = c.cik and x.outcome_key = c.outcome_key
where c.n > coalesce(x.max_rows, 0)
