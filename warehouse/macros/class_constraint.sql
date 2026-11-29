{#
  Text slice C task C8 (2026-11-29): the constraints K1 to K10 between the class of a position and the numbers on its row, evaluated from
  the data of seed class_constraint (no class word and no constraint is written here).

  class_constraint_eval(base): `base` is the name of a relation with one row per position: accession, context_id, category (null: none),
  category_source, family (the seed class_category.family of the category), lien (the published lien, null: none), the facts has_principal,
  has_rate, has_spread, has_reference_rate, has_shares, has_nonzero_fact, fair_value_not_positive (macro name_row_facts), and any other
  columns, which are passed through. Returns one row per position and constraint of the seed: the base columns plus facts_present (the
  names of the facts on the row, joined by +; fact no_lien is present where there is no lien), constraint_name, constraint_in_words,
  kind, result and reason.
    A position with no category is not_applicable with reason no_category for every constraint. A constraint that does not apply to the
    category's family or category is not_applicable with no reason.
    require   fail when none of the constraint's facts is on the row (reason no_terms). With zero_rule the decision of slice L's N6
              (macro name_n6_result, ruling 29a): a row whose facts are all zero and whose fair value is not above zero fails with reason
              no_terms_fair_value_not_positive; a zero on a row with a fair value above zero counts as present.
    forbid    fail when one of the facts is on the row, unless one of unless_facts is too (reason: info_reason, or the facts found).
    info      never fails: not_applicable, with the reason (info_reason, or the facts found) where a fact is on the row.
    A category whose only source is the label fallback is evaluated, and its reason gets the word label_only.
  Cases: unit test int_text_class_constraint_cases (invented values and an invented constraint table) and tests/class_constraint_seed_valid.sql.
#}
{% macro class_constraint_eval(base) %}
with b as (
    select *
        , list_filter([case when has_principal then 'principal' end, case when has_rate then 'rate' end
                       , case when has_spread then 'spread' end, case when has_reference_rate then 'reference_rate' end
                       , case when has_shares then 'shares' end, case when lien is null then 'no_lien' end], x -> x is not null) as present
    from {{ base }}
)

, k as (
    select constraint_id, in_words, kind
        , nullif(applies_family, '') as applies_family, nullif(applies_category, '') as applies_category
        , nullif(except_category, '') as except_category
        , string_split(facts, ';') as facts_list
        , case when nullif(unless_facts, '') is null then []::varchar[] else string_split(unless_facts, ';') end as unless_list
        , nullif(info_reason, '') as info_reason, coalesce(zero_rule, false) as zero_rule
    from {{ ref('class_constraint') }}
)

, e as (
    select b.*, k.constraint_id, k.in_words, k.kind, k.info_reason, k.zero_rule
        , b.category is not null
          and (k.applies_family is null or b.family = k.applies_family)
          and (k.applies_category is null or b.category = k.applies_category)
          and (k.except_category is null or b.category <> k.except_category) as applies
        , list_filter(k.facts_list, x -> list_contains(b.present, x)) as hit
        , list_filter(k.unless_list, x -> list_contains(b.present, x)) as unless_hit
    from b cross join k
)

, r as (
    select *
        , case
            when not applies then 'not_applicable'
            when kind = 'require' and zero_rule then
                {{ name_n6_result('true', 'len(hit) > 0', 'has_nonzero_fact', 'fair_value_not_positive') }}
            when kind = 'require' then case when len(hit) = 0 then 'fail' else 'pass' end
            when kind = 'forbid' then case when len(hit) > 0 and len(unless_hit) = 0 then 'fail' else 'pass' end
            else 'not_applicable'
          end as result
    from e
)

select * exclude (present, applies, hit, unless_hit, info_reason, zero_rule, in_words, constraint_id)
    , array_to_string(present, '+') as facts_present
    , constraint_id as constraint_name
    , in_words as constraint_in_words
    , nullif(concat_ws('; '
        , case when category is null then 'no_category'
               when not applies then null
               when kind = 'require' and len(hit) = 0 then 'no_terms'
               when kind = 'require' and result = 'fail' then 'no_terms_fair_value_not_positive'
               when kind = 'forbid' and result = 'fail' then coalesce(info_reason, array_to_string(hit, '+'))
               when kind = 'info' and len(hit) > 0 then coalesce(info_reason, array_to_string(hit, '+')) end
        , case when applies and category_source = 'label' then 'label_only' end), '') as reason
from r
{% endmacro %}
