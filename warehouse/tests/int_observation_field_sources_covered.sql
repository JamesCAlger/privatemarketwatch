-- Slice 6 S2 (2026-12-14): nothing a source model holds for a published position is dropped by the observation tables because
-- macro observation_fields does not list it. A field of int_field_corrected, int_class_corrected or int_name_corrected that is not a
-- field of the macro; a currency on a published row of int_field_corrected other than the principal's and the cost's (the two
-- *_currency fields), or an FX rate other than the dollar principal's (principal_fx_rate); a status of seed footnote_status marked
-- is_published that has no field (nonaccrual is nonaccrual_status, from int_position_nonaccrual; any other code is its own field).
-- Returns one row per problem. Error, ceiling 0.
{%- set fields = observation_fields() %}

with field_list as (
    select * from (values
    {%- for f in fields %}
        ('{{ f.field }}', '{{ f.source_model }}'){{ ',' if not loop.last }}
    {%- endfor %}
    ) t(field, source_model)
)

, published as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, corrected as (
    select f.field, f.currency, f.fx_rate
    from {{ ref('int_field_corrected') }} f
    semi join published p on p.accession = f.accession and p.context_id = f.context_id
)

, source_field as (
    select distinct 'int_field_classed' as source_model, field from corrected
    union all
    select distinct 'int_class_corrected', field from {{ ref('int_class_corrected') }}
    union all
    select distinct 'int_name_corrected', field from {{ ref('int_name_corrected') }}
    union all select 'int_position_commitment_status', 'commitment_status'
)

, published_status as (
    select case when status_code = 'nonaccrual' then 'nonaccrual_status' else status_code end as field
    from {{ ref('footnote_status') }}
    where is_published
)

select 'source field not in observation_fields' as problem, s.source_model, s.field, null::bigint as n
from source_field s anti join field_list f on f.source_model = s.source_model and f.field = s.field
union all
select 'currency on a field with no _currency field', 'int_field_corrected', field, count(*)
from corrected
where currency is not null and field || '_currency' not in (select field from field_list)
group by field
union all
select 'fx rate on a field other than principal_amount_usd', 'int_field_corrected', field, count(*)
from corrected
where fx_rate is not null and field <> 'principal_amount_usd'
group by field
union all
select 'published footnote status with no field', 'footnote_status', s.field, null
from published_status s anti join field_list f on f.field = s.field
