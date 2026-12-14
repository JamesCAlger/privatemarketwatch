-- Slice 6: what the signed class-value rules apply in int_field_classed, per rule, field and fund.
select rule, field, cik, count(*) as applied, count(*) filter (where value is distinct from value_before) as value_changed
     , min(value) as value_min, max(value) as value_max
from main.int_field_classed where applied group by all order by 1, 2, 3
