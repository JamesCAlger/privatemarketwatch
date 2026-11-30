-- Text slice C task C11: every value of seed cmp_class_cause_value exists in the list its side names (family and category in
-- class_category, lien in class_lien, issuer_kind in class_issuer_category (fix round 1), production in class_prod_value for the field
-- named), the side is one of the six, field is '*'
-- exactly where the side is not production or rolled_up, and a row is not repeated. Ceiling 0 (error): a misspelt value would make a cause
-- test of cmp_class silently match nothing. Reads seeds only. Final fix wave (ruling 46): side rolled_up (this layer's value in production's
-- schema), checked against class_prod_value like production.
with s as (
    select * from {{ ref('cmp_class_cause_value') }}
)

select value_set, side, field, value, 'unknown side or field marker' as problem
from s
where side not in ('family', 'category', 'lien', 'issuer_kind', 'production', 'rolled_up')
   or (side in ('production', 'rolled_up')) = (field = '*')
union all
select value_set, side, field, value, 'issuer kind not in class_issuer_category'
from s
where side = 'issuer_kind' and value not in (select issuer_kind from {{ ref('class_issuer_category') }} where issuer_kind is not null)
union all
select value_set, side, field, value, 'family not in class_category'
from s
where side = 'family' and value not in (select family from {{ ref('class_category') }})
union all
select value_set, side, field, value, 'category not in class_category'
from s
where side = 'category' and value not in (select value from {{ ref('class_category') }})
union all
select value_set, side, field, value, 'lien not in class_lien'
from s
where side = 'lien' and value not in (select value from {{ ref('class_lien') }})
union all
select s.value_set, s.side, s.field, s.value, 'production or rolled-up value not in class_prod_value'
from s
left join {{ ref('class_prod_value') }} p on p.field = s.field and p.value = s.value
where s.side in ('production', 'rolled_up') and p.field is null
union all
select value_set, side, field, value, 'repeated row'
from s
group by 1, 2, 3, 4
having count(*) > 1
