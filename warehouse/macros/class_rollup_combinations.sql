{#- Text slice C task C2. Every combination of the three value lists (seeds class_category, class_lien, class_type; lien
    and type may also be '(empty)') and the two issuer kinds (company, fund_vehicle), with is_allowed: the combination
    makes sense. The rule (data, not a word list): a lien only with a category whose takes_lien is true (a debt
    category), and the category fund_interest only with the issuer kind fund_vehicle (the category says the issuer is a
    fund). Every other combination is allowed, including odd ones such as a loan printed as units; the type list does not
    restrict the category. combo_id is category|lien|instrument_type|issuer_kind. -#}
{% macro class_rollup_combinations() -%}
(
    with cat as (select value as category, takes_lien from {{ ref('class_category') }})
    , lien as (select value as lien from {{ ref('class_lien') }} union all select '(empty)')
    , typ as (select value as instrument_type from {{ ref('class_type') }} union all select '(empty)')
    , kind as (select * from (values ('company'), ('fund_vehicle')) as k(issuer_kind))
    select cat.category || '|' || lien.lien || '|' || typ.instrument_type || '|' || kind.issuer_kind as combo_id
        , cat.category, lien.lien, typ.instrument_type, kind.issuer_kind
        , (lien.lien = '(empty)' or cat.takes_lien)
          and (cat.category <> 'fund_interest' or kind.issuer_kind = 'fund_vehicle') as is_allowed
    from cat cross join lien cross join typ cross join kind
)
{%- endmacro %}
