{#- Footnote statuses slice, spec section 2 (owner 2026-12-17): why a position has a commitment status; first match wins, null is no
marker. marker_and_positive_value is an INFERENCE: only fees are booked on an undrawn line, so a positive cost means something was
drawn. It says the filing marks the row as partly unfunded and the row shows a drawn amount; the undrawn amount may be outside the row
(in the fund's commitments table, or on a separate undrawn row of the same facility). A marker left on a loan that is now fully drawn also
reads as partly_drawn. A row whose note says nothing was drawn and whose fair value is positive is not resolved here: it is unclear, and is listed
by int_commitment_table_detail. -#}
{% macro commitment_status_basis(says_undrawn, under_heading, is_marked, cost, fair_value) -%}
case
    when {{ says_undrawn }} and {{ fair_value }} <= 0 then 'note_says_undrawn'
    when {{ under_heading }} and {{ fair_value }} <= 0 then 'commitment_heading'
    when {{ is_marked }} and not {{ says_undrawn }} and {{ cost }} > 0 and {{ fair_value }} > 0 then 'marker_and_positive_value'
    when {{ is_marked }} then 'marker_extent_not_shown'
end
{%- endmacro %}

{#- The published value of a basis. -#}
{% macro commitment_status_value(basis) -%}
case {{ basis }}
    when 'note_says_undrawn' then 'undrawn'
    when 'commitment_heading' then 'undrawn'
    when 'marker_and_positive_value' then 'partly_drawn'
    when 'marker_extent_not_shown' then 'unclear'
end
{%- endmacro %}
