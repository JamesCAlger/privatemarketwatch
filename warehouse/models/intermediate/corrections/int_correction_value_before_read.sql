-- The warehouse's reading, before any correction, of the target contexts that are NOT filed positions (slice 7 task 4, fix round 1).
-- A filed position has its rows in int_field_normalised; a context a correction makes a position, or one the filing holds a
-- value on but no row role makes a position, has none. This model reads those contexts with the same macros as int_field_reread's
-- run 'raw' (field_read, field_rule, rate_scale, rate_tag_cell, amount_normalised, rate_normalised), over the source rows of the
-- targets (int_correction_target) that have no row in int_field_normalised. One row per (accession, context_id, field), with the
-- columns int_correction_value_before takes: value, currency, fx_rate, status, value_date, rate_kind and read_unit (the unit the
-- field was read in; null for a rate field, as in int_field_reread).
--
-- int_field_reread is NOT read: it depends on int_row_corrected, which depends on int_correction_screen, which reads
-- int_correction_value_before (a loop). int_correction_target, int_field_normalised and int_source_row have no correction
-- model above them that reads this one. tests/int_correction_value_before_equals_application.sql shows the result equals what
-- int_correction_application reports as value_before wherever a correction is applied or a no_op.
with target_context as (
    select distinct accession, context_id
    from {{ ref('int_correction_target') }}
    where context_id is not null and step in ('filed', 'converted', 'reading_input', 'companion')
)

, normalised_context as (
    select distinct accession, context_id from {{ ref('int_field_normalised') }}
)

, nr_position as (
    select s.accession, s.context_id, s.cik, s.report_date
    from target_context x
    join {{ ref('int_source_row') }} s on s.accession = x.accession and s.context_id = x.context_id
    anti join normalised_context nc on nc.accession = x.accession and nc.context_id = x.context_id
)

, nr_read as (
    {{ field_read('nr_position') }}
)

, nr_rule as (
    {{ field_rule('nr_read') }}
)

, nr_scale as (
    {{ rate_scale('nr_read') }}
)

, nr_cell as (
    {{ rate_tag_cell('nr_read') }}
)

, nr_amount as (
    {{ amount_normalised('nr_rule', 'nr_read') }}
)

, nr_rate as (
    {{ rate_normalised('nr_rule', 'nr_read', 'nr_scale', 'nr_cell', ref('int_text_maturity_read')) }}
)

select a.accession, a.context_id, a.field, a.value, a.currency, a.fx_rate, a.status, a.value_date, a.rate_kind
    , rd.unit as read_unit
from nr_amount a
left join nr_read rd on rd.accession = a.accession and rd.context_id = a.context_id and rd.field = a.field
union all
select a.accession, a.context_id, a.field, a.value, a.currency, a.fx_rate, a.status, a.value_date, a.rate_kind
    , cast(null as varchar) as read_unit
from nr_rate a
