-- Owner ruling of 2026-11-30 (HANDOFF ruling 56): every non-empty fund_vehicle_category of seed class_category is a value of the list
-- whose family is fund, it sits only on a category of the equity family, and the fund-family value takes no lien. Ceiling 0, error: a
-- value outside the list or on a debt category would let the read's fund-vehicle step publish a value no roll-up row knows, or turn a
-- debt claim on a fund vehicle into an ownership interest (plan question 7 stands: a debt claim keeps its debt category).
select c.value, c.fund_vehicle_category, 'fund_vehicle_category not a fund-family value of the list' as problem
from {{ ref('class_category') }} c
left join {{ ref('class_category') }} t on t.value = c.fund_vehicle_category
where nullif(trim(c.fund_vehicle_category), '') is not null and (t.value is null or t.family <> 'fund' or t.takes_lien)
union all
select c.value, c.fund_vehicle_category, 'fund_vehicle_category on a category outside the equity family'
from {{ ref('class_category') }} c
where nullif(trim(c.fund_vehicle_category), '') is not null and c.family <> 'equity'
