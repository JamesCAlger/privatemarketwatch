-- Slice 7 Part 2 Task 4 (2026-12-18): the value a correction of one field would replace, as text: the warehouse's reading before any
-- correction. Moved out of int_correction_value_before (slice 7 task 4) so that int_position_value_before states the value the same
-- way for every published position and field. '(empty)' where nothing is read.
--   layer_field  the SQL of the field's layer field (seed correction_field.layer_field, null where empty)
--   n            the alias of the base row: a row of int_field_normalised (with read_unit from int_field_read) or of
--                int_correction_value_before_read, joined on the field the layer field is held on
-- currency: the read's currency, or for a normalised row the ISO code of the unit it was read in; fx_rate: the row's FX rate;
-- rate_kind: the kind of the interest_rate row; maturity_date: the date as YYYY-MM-DD; any other: the value as text.
{% macro value_before_text(layer_field, n) -%}
coalesce(
        case
            when {{ layer_field }} = 'currency' then coalesce({{ n }}.currency, case when {{ n }}.status = 'normalised'
                then nullif(regexp_extract({{ n }}.read_unit, '^iso4217:([A-Z]{3})$', 1), '') end)
            when {{ layer_field }} = 'fx_rate' then cast({{ n }}.fx_rate as varchar)
            when {{ layer_field }} = 'rate_kind' then {{ n }}.rate_kind
            when {{ layer_field }} = 'maturity_date' then cast({{ n }}.value_date as varchar)
            else cast({{ n }}.value as varchar)
          end, '(empty)')
{%- endmacro %}
