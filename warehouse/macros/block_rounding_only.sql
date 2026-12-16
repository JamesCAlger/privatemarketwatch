{#- Owner ruling 2026-12-16 (check repair of the block reconciliation): a block of status not_tied whose difference can be
rounding alone raises no finding. "Can be rounding alone" is BOTH:
  - at most var block_rounding_units printing units (2: every such block measured on 2026-12-15 was 1 or 2 units), and
  - at most half a printing unit per member plus half for the total itself ((member_count + 1) / 2): the most that
    rounding each printed member and the printed total can add up to. For a block of one member that is 1 unit.
The second bound alone is too loose for a large block: a fund total of 714 members would pass at 357 units, and one
fund total of 2024-12-31, 89 units off because one commitment row is not a placed position, would be cleared.
The block keeps status not_tied in int_block_check (nothing downstream treats it as tied); only the finding is withheld.
Arguments: SQL expressions for the difference in printing units and the member count. Null in, false out. -#}
{% macro block_rounding_only(difference_units, member_count) -%}
coalesce(
    round(abs({{ difference_units }}), 6) <= least({{ var('block_rounding_units') }}, ({{ member_count }} + 1) / 2.0)
    , false)
{%- endmacro %}
