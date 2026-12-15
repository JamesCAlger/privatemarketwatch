-- Slice 6 S1 (2026-12-14): int_maturity_precision has a precision exactly where the corrected maturity has a date. Every
-- maturity_date row of int_field_corrected with a value_date has exactly one precision row with the same date and a
-- precision; no precision row exists without one. Returns one row per problem. Ceiling 0, error.
with corrected as (
    select accession, context_id, value_date
    from {{ ref('int_field_corrected') }}
    where field = 'maturity_date' and value_date is not null
)

select 'dated maturity without one precision' as problem, c.accession, c.context_id
from corrected c
left join {{ ref('int_maturity_precision') }} p on p.accession = c.accession and p.context_id = c.context_id
group by c.accession, c.context_id
having count(p.precision) <> 1 or bool_or(p.value_date is distinct from c.value_date)
union all
select 'precision without a dated maturity', p.accession, p.context_id
from {{ ref('int_maturity_precision') }} p
anti join corrected c on c.accession = p.accession and c.context_id = p.context_id
