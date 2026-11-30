{#
  Text slice C task C8 (2026-11-29): the constraints between the class of a position and the numbers on its row, evaluated from
  the data of seed class_constraint (no class word and no constraint is written here).

  class_constraint_eval(base): `base` is the name of a relation with one row per position: accession, context_id, category (null: none),
  category_source, family (the seed class_category.family of the category), lien (the published lien, null: none), the facts has_principal,
  has_principal_nonzero, has_rate, has_spread, has_reference_rate, has_shares, has_nonzero_fact, fair_value_not_positive (macro
  name_row_facts), and any other columns, which are passed through. Returns one row per position and constraint of the seed: the base
  columns plus facts_present (the names of the facts on the row, joined by +; fact no_lien is present where there is no lien, no_principal
  where there is no tagged principal, principal_nonzero where a tagged principal is not zero), constraint_name, constraint_in_words, kind,
  result and reason.
    A position with no category is not_applicable with reason no_category for every constraint. A constraint that does not apply to the
    category's family or category is not_applicable with no reason. except_category may list several categories, separated by semicolons.
    require   fail when none of the constraint's facts is on the row (reason no_terms). With zero_rule the decision of slice L's N6
              (macro name_n6_result, ruling 29a): a row whose facts are all zero and whose fair value is not above zero fails with reason
              no_terms_fair_value_not_positive; a zero on a row with a fair value above zero counts as present.
    forbid    fail when one of the facts is on the row, unless one of unless_facts is too (reason: info_reason, or the facts found).
              A pass on a row that carries one of pass_note_facts gets the reason pass_note (fix round 1: a tagged zero principal on equity).
    info      never fails: not_applicable, with the reason (info_reason, or the facts found) where a fact is on the row. With split_facts the
              reason is followed by / and what else is on the row: each split fact present, joined by _and_ (one: _only), or nothing.
    A category whose only source is the label fallback is evaluated, and its reason gets the word label_only.
  Cases: tests/int_text_class_constraint_cases.sql (invented rows, the real seed), unit test int_text_class_constraint_model_cases and
  tests/class_constraint_seed_valid.sql.
#}
{% macro class_constraint_eval(base) %}
with b as (
    select *
        , list_filter([case when has_principal then 'principal' end, case when has_principal_nonzero then 'principal_nonzero' end
                       , case when not has_principal then 'no_principal' end, case when has_rate then 'rate' end
                       , case when has_spread then 'spread' end, case when has_reference_rate then 'reference_rate' end
                       , case when has_shares then 'shares' end, case when lien is null then 'no_lien' end], x -> x is not null) as present
    from {{ base }}
)

, k as (
    select constraint_id, in_words, kind
        , nullif(applies_family, '') as applies_family, nullif(applies_category, '') as applies_category
        , case when nullif(except_category, '') is null then []::varchar[] else string_split(except_category, ';') end as except_list
        , string_split(facts, ';') as facts_list
        , case when nullif(unless_facts, '') is null then []::varchar[] else string_split(unless_facts, ';') end as unless_list
        , case when nullif(pass_note_facts, '') is null then []::varchar[] else string_split(pass_note_facts, ';') end as note_list
        , case when nullif(split_facts, '') is null then []::varchar[] else string_split(split_facts, ';') end as split_list
        , nullif(info_reason, '') as info_reason, nullif(pass_note, '') as pass_note, coalesce(zero_rule, false) as zero_rule
    from {{ ref('class_constraint') }}
)

, e as (
    select b.*, k.constraint_id, k.in_words, k.kind, k.info_reason, k.pass_note, k.zero_rule, k.split_list
        , b.category is not null
          and (k.applies_family is null or b.family = k.applies_family)
          and (k.applies_category is null or b.category = k.applies_category)
          and not list_contains(k.except_list, b.category) as applies
        , list_filter(k.facts_list, x -> list_contains(b.present, x)) as hit
        , list_filter(k.unless_list, x -> list_contains(b.present, x)) as unless_hit
        , list_filter(k.note_list, x -> list_contains(b.present, x)) as note_hit
        , list_filter(k.split_list, x -> list_contains(b.present, x)) as split_hit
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

select * exclude (present, applies, hit, unless_hit, note_hit, split_hit, split_list, info_reason, pass_note, zero_rule, in_words, constraint_id)
    , array_to_string(present, '+') as facts_present
    , constraint_id as constraint_name
    , in_words as constraint_in_words
    , nullif(concat_ws('; '
        , case when category is null then 'no_category'
               when not applies then null
               when kind = 'require' and len(hit) = 0 then 'no_terms'
               when kind = 'require' and result = 'fail' then 'no_terms_fair_value_not_positive'
               when kind = 'forbid' and result = 'fail' then coalesce(info_reason, array_to_string(hit, '+'))
               when kind = 'forbid' and result = 'pass' and len(note_hit) > 0 then pass_note
               when kind = 'info' and len(hit) > 0 then coalesce(info_reason, array_to_string(hit, '+'))
                    || case when len(split_list) > 0 then '/' || case when len(split_hit) = 0 then 'nothing'
                                                                      when len(split_hit) = 1 then split_hit[1] || '_only'
                                                                      else array_to_string(split_hit, '_and_') end
                            else '' end end
        , case when applies and category_source = 'label' then 'label_only' end), '') as reason
from r
{% endmacro %}
