{#- Text slice C task C2. The roll-up rules of int_class_rollup that match each combination of combo_rel, for every
    target field, with the best (highest) specificity among them and how many rules share it. combo_rel has the columns
    combo_id, category, lien, instrument_type, issuer_kind; an empty lien or instrument type is NULL or '(empty)'.
    Returns one row per (combo_id, target_field, matching rule) with is_best (the rule has the best specificity) and
    n_best (rules at the best specificity: 1 is a decision, 2 or more a tie, which tests/class_rollup_no_tie.sql
    forbids). A consumer keeps is_best rows. A (combo_id, target_field) with no row has no roll-up for that field. -#}
{% macro class_rollup_match(combo_rel) -%}
(
    with rollup_combo as (
        select combo_id
            , category
            , coalesce(nullif(lien, ''), '(empty)') as lien
            , coalesce(nullif(instrument_type, ''), '(empty)') as instrument_type
            , issuer_kind
        from {{ combo_rel }}
    )

    , matched as (
        select c.combo_id, r.target_field, r.rule_id, r.target_value, r.target_status, r.specificity
        from rollup_combo c
        join {{ ref('int_class_rollup') }} r
          on (r.category = '*' or r.category = c.category)
         and (r.lien = '*' or r.lien = c.lien)
         and (r.instrument_type = '*' or r.instrument_type = c.instrument_type)
         and (r.issuer_kind = '*' or r.issuer_kind = c.issuer_kind)
    )

    , ranked as (
        select *, max(specificity) over (partition by combo_id, target_field) as best_specificity
        from matched
    )

    select combo_id, target_field, rule_id, target_value, target_status, specificity
        , specificity = best_specificity as is_best
        , count(*) filter (where specificity = best_specificity) over (partition by combo_id, target_field) as n_best
    from ranked
)
{%- endmacro %}
