-- Slice 6 S2 (2026-12-14; spec 2.8): int_observation is the pivot of int_observation_field. For every position and field, the wide
-- column, cast to text, equals the long row's value text (a boolean column true is 'true', empty where the long value is empty), and
-- fields_unresolved is exactly the sorted list of the long rows of status_class unresolved. The comparison runs through the text form,
-- not through the typed columns the pivot reads, so a field pivoted from the wrong column or typed wrongly is caught. And
-- wh_fact_observation's fair_value equals int_observation's on every row. Returns one row per difference. Error, ceiling 0.
{%- set fields = observation_fields() %}

with long as (
    select accession, context_id, field, value, status_class from {{ ref('int_observation_field') }}
)

, wide_text as (
    {%- for f in fields %}
    select accession, context_id, '{{ f.field }}' as field, cast({{ f.field }} as varchar) as value
    from {{ ref('int_observation') }}
    {{ 'union all' if not loop.last }}
    {%- endfor %}
)

, long_unresolved as (
    select accession, context_id, list_sort(list(field)) as fields
    from long
    where status_class = 'unresolved'
    group by 1, 2
)

select 'wide value differs from long value' as problem, l.accession, l.context_id, l.field, l.value as long_value, w.value as wide_value
from long l
join wide_text w on w.accession = l.accession and w.context_id = l.context_id and w.field = l.field
where w.value is distinct from l.value
union all
select 'fields_unresolved differs', o.accession, o.context_id, null, array_to_string(coalesce(u.fields, []::varchar[]), ','),
    array_to_string(o.fields_unresolved, ',')
from {{ ref('int_observation') }} o
left join long_unresolved u on u.accession = o.accession and u.context_id = o.context_id
where o.fields_unresolved is distinct from coalesce(u.fields, []::varchar[])
union all
select 'wh_fact_observation fair_value differs', o.accession, o.context_id, 'fair_value', cast(o.fair_value as varchar),
    cast(m.fair_value as varchar)
from {{ ref('int_observation') }} o
join {{ ref('wh_fact_observation') }} m on m.accession_number = o.accession and m.src_context_id = o.context_id
where m.fair_value is distinct from o.fair_value
