-- Text slice C task C2 fix round 1: the resolved roll-up, one row per combination of the three value lists and the issuer
-- kind (macro class_rollup_combinations: 14 categories x 9 liens x 12 types x 2 issuer kinds = 3,024), with the six
-- production targets, the rule that gave each, and rollup_status:
--   complete   every one of the six fields has a value (empty counts as a value where the rule says production is empty);
--   undecided  every field has a rule, and at least one rule is 'undecided' (production decides it from words in a
--              fund's name, which these keys do not hold);
--   incomplete at least one field has no rule: a combination that makes no sense (is_allowed false).
-- LATER TASKS READ ONLY THIS MODEL, keyed on (category, lien, instrument_type, issuer_kind), and use the targets only where
-- rollup_status is complete (or undecided, for the fields that hold a value). A read with no category has no row here,
-- so no roll-up. Tests: tests/class_rollup_status_matches_allowed.sql (no allowed combination is incomplete, every
-- disallowed one is). Empty lien or type is '(empty)' in the key columns. Global: no fund appears here.
with combo as (
    select * from {{ class_rollup_combinations() }}
)

, best as (
    select * from {{ class_rollup_match('combo') }} m where m.is_best
)

, by_field as (
    select combo_id
        {%- for f in ['asset_category', 'lien_position', 'instrument_type', 'asset_class', 'exposure_type', 'index_classification'] %}
        , max(case when target_field = '{{ f }}' then target_value end) as {{ f }}
        , max(case when target_field = '{{ f }}' then target_status end) as {{ f }}_status
        , max(case when target_field = '{{ f }}' then rule_id end) as {{ f }}_rule_id
        {%- endfor %}
        , count(distinct target_field) as fields_with_rule
        , count(*) filter (where target_status = 'undecided') as fields_undecided
    from best
    group by combo_id
)

select c.combo_id
    , c.category
    , c.lien
    , c.instrument_type as read_instrument_type
    , c.issuer_kind
    , c.is_allowed
    {%- for f in ['asset_category', 'lien_position', 'instrument_type', 'asset_class', 'exposure_type', 'index_classification'] %}
    , p.{{ f }} as {{ 'prod_' ~ f }}
    , coalesce(p.{{ f }}_status, 'no_rule') as {{ 'prod_' ~ f }}_status
    , p.{{ f }}_rule_id as {{ 'prod_' ~ f }}_rule_id
    {%- endfor %}
    , case
        when coalesce(p.fields_with_rule, 0) < 6 then 'incomplete'
        when p.fields_undecided > 0 then 'undecided'
        else 'complete'
      end as rollup_status
from combo c
left join by_field p on p.combo_id = c.combo_id
