-- Text slice C task C2, the false-positive case of the roll-up: a category that takes no lien (equity, warrant, fund
-- interest, structured, derivative, cash, other: takes_lien false in seed class_category) printed with a lien gets no
-- roll-up. Two checks: (1) no rule of such a category keys a lien other than '(empty)'; (2) no such combination with a
-- lien resolves all six target fields. Returns each breaking rule or combination. Ceiling 0: a lien on equity is a
-- reading error to be listed (task C8), not something to roll up.
with no_lien_cat as (
    select value as category from {{ ref('class_category') }} where not takes_lien
)
, combo as (
    select c.* from {{ class_rollup_combinations() }} c
    join no_lien_cat n on n.category = c.category
    where c.lien <> '(empty)'
)
, resolved as (
    select combo_id, count(distinct target_field) as fields
    from {{ class_rollup_match('combo') }} m
    where m.is_best
    group by combo_id
)
select r.rule_id as item, 'rule of a no-lien category keys a lien' as problem
from {{ ref('class_rollup') }} r
join no_lien_cat n on n.category = r.category
where r.lien <> '(empty)'
union all
select combo_id, 'no-lien category with a lien resolves all six fields'
from resolved
where fields = 6
