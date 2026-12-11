-- Text slice C task C2 fix round 1: in the resolved roll-up (int_class_rollup_resolved) no allowed combination is
-- 'incomplete' (every allowed combination has a rule for each of the six fields, a value or 'undecided'), and every
-- disallowed combination is 'incomplete' and emits no production targets (a lien on a category whose
-- takes_lien is false, or fund_interest with a company issuer). Also: the model holds every combination of the lists
-- (categories x (liens + none) x (types + none) x 2 issuer kinds). Returns each breaking combination. Ceiling 0: an
-- allowed combination with a gap leaves a read position with no roll-up and no reason; a disallowed one with a roll-up
-- would publish a value for a reading error (task C8 lists those).
select combo_id, rollup_status, is_allowed, 'allowed but incomplete' as problem
from {{ ref('int_class_rollup_resolved') }}
where is_allowed and rollup_status = 'incomplete'
union all
select combo_id, rollup_status, is_allowed, 'disallowed but not incomplete'
from {{ ref('int_class_rollup_resolved') }}
where not is_allowed and rollup_status <> 'incomplete'
union all
select combo_id, rollup_status, is_allowed, 'incomplete combination exposes a production target'
from {{ ref('int_class_rollup_resolved') }}
where rollup_status = 'incomplete' and (
    {%- for f in ['asset_category', 'lien_position', 'instrument_type', 'asset_class', 'exposure_type', 'index_classification'] %}
    {% if not loop.first %}or {% endif %}prod_{{ f }} is not null or prod_{{ f }}_rule_id is not null
    or prod_{{ f }}_status is distinct from 'no_rule'
    {%- endfor %}
)
union all
select 'all', cast(n as varchar), null, 'combination count differs from the lists'
from (
    select (select count(*) from {{ ref('int_class_rollup_resolved') }}) as n
        , (select count(*) from {{ ref('class_category') }})
          * ((select count(*) from {{ ref('class_lien') }}) + 1)
          * ((select count(*) from {{ ref('class_type') }}) + 1) * 2 as expected
)
where n <> expected
