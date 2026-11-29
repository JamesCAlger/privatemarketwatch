-- Text slice C task C2: every key of seed class_rollup that is not '*' is a value of its list: category in class_category,
-- lien in class_lien or '(empty)', instrument_type in class_type or '(empty)', issuer_kind company or fund_vehicle.
-- category may not be '(empty)': every read position gets a category or is listed unmapped (task C4), never rolled up
-- without one. Returns each key that is in no list. Ceiling 0: a key outside the lists can never match a read value, so
-- the rule is dead or misspelt.
select rule_id, 'category' as key_name, category as key_value
from {{ ref('class_rollup') }}
where category <> '*' and category not in (select value from {{ ref('class_category') }})
union all
select rule_id, 'lien', lien
from {{ ref('class_rollup') }}
where lien not in ('*', '(empty)') and lien not in (select value from {{ ref('class_lien') }})
union all
select rule_id, 'instrument_type', instrument_type
from {{ ref('class_rollup') }}
where instrument_type not in ('*', '(empty)') and instrument_type not in (select value from {{ ref('class_type') }})
union all
select rule_id, 'issuer_kind', issuer_kind
from {{ ref('class_rollup') }}
where issuer_kind not in ('*', 'company', 'fund_vehicle')
union all
select rule_id, 'null key', null
from {{ ref('class_rollup') }}
where category is null or lien is null or instrument_type is null or issuer_kind is null
