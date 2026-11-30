-- Owner rulings of 2026-11-30 (HANDOFF rulings 56 and 57): every non-empty fund_vehicle_category of seed class_category is a value of the
-- list whose family is fund and which takes no lien, and it sits only on a category of the equity family or on debt_security. Ceiling 0,
-- error. Ruling 57 (owner): a bond, note or certificate of a page-stated fund vehicle is fund_interest "for consistency". The boundary that
-- loan and debt_unspecified are NOT stepped is the controller's: a loan to a fund (fund finance, a subscription or NAV facility) is a real
-- loan, not part ownership. A value on loan or debt_unspecified, or a value outside the list, fails here.
select c.value, c.fund_vehicle_category, 'fund_vehicle_category not a fund-family value of the list that takes no lien' as problem
from {{ ref('class_category') }} c
left join {{ ref('class_category') }} t on t.value = c.fund_vehicle_category
where nullif(trim(c.fund_vehicle_category), '') is not null and (t.value is null or t.family <> 'fund' or t.takes_lien)
union all
select c.value, c.fund_vehicle_category, 'fund_vehicle_category on a category outside the equity family and debt_security'
from {{ ref('class_category') }} c
where nullif(trim(c.fund_vehicle_category), '') is not null and c.family <> 'equity' and c.value <> 'debt_security'
