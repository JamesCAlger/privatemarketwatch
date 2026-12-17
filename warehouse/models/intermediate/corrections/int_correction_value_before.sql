-- The value each amount, rate, currency, rate kind or date correction would replace: the normalised read before any
-- correction (slice 7). One row per correction target. value_before is text, '(empty)' where nothing is read. Names, classes
-- and industries are compared in their own models, which hold the value before.
select
    t.correction_id
    , t.accession
    , t.context_id
    , coalesce(
        case
            when t.layer_field = 'currency' then coalesce(n.currency, case when n.status = 'normalised'
                then nullif(regexp_extract(rd.unit, '^iso4217:([A-Z]{3})$', 1), '') end)
            when t.layer_field = 'fx_rate' then cast(n.fx_rate as varchar)
            when t.layer_field = 'rate_kind' then n.rate_kind
            when t.layer_field = 'maturity_date' then cast(n.value_date as varchar)
            else cast(n.value as varchar)
          end, '(empty)') as value_before
from {{ ref('int_correction_target') }} t
left join {{ ref('correction_field') }} m
    on m.correction_field = t.field and regexp_full_match(t.store, m.store_pattern)
left join {{ ref('int_field_normalised') }} n
    on n.accession = t.accession and n.context_id = t.context_id
    and n.field = case when t.step = 'companion' then m.companion_of
                       when t.layer_field = 'rate_kind' then 'interest_rate' else t.layer_field end
left join {{ ref('int_field_read') }} rd
    on rd.accession = n.accession and rd.context_id = n.context_id and rd.field = n.field
where t.context_id is not null and t.step in ('filed', 'converted', 'reading_input', 'companion')
