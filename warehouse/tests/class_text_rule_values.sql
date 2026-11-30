-- Text slice C task C3: every value of a class_text rule is in its global list (seeds class_category, class_lien, class_type), a
-- lien sits only on a category that takes one (class_category.takes_lien; fix round 1, ruling 10: never with no category),
-- issuer_kind is null or fund_vehicle (ruling 11), every under_category value is a category, only an instrument_text rule has a
-- condition, a states_no_class rule states nothing, and every other rule states something (a category, lien, type or issuer
-- kind). Ceiling 0, error. The loader refuses the same cases; this test checks the loaded rows against the seeds the build uses.
with r as (select * from {{ ref('int_class_text_rule') }})
, cat as (select value, takes_lien from {{ ref('class_category') }})
, bad_condition as (
    select distinct r.rule_id
    from r, unnest(r.under_category) as u(v)
    where u.v not in (select value from cat)
)
select rule_id, 'category not in class_category' as problem from r
where category is not null and category not in (select value from cat)
union all
select rule_id, 'lien not in class_lien' from r
where lien is not null and lien not in (select value from {{ ref('class_lien') }})
union all
select rule_id, 'instrument_type not in class_type' from r
where instrument_type is not null and instrument_type not in (select value from {{ ref('class_type') }})
union all
select r.rule_id, 'lien on a category that takes none' from r join cat on cat.value = r.category
where r.lien is not null and not cat.takes_lien
union all
select rule_id, 'lien with no category' from r where lien is not null and category is null
union all
select rule_id, 'issuer_kind not fund_vehicle' from r where issuer_kind is not null and issuer_kind <> 'fund_vehicle'
union all
select rule_id, 'under_category value not a category' from bad_condition
union all
select rule_id, 'condition on a heading rule' from r where under_category is not null and source <> 'instrument_text'
union all
select rule_id, 'source not instrument_text or heading' from r where source not in ('instrument_text', 'heading')
union all
select rule_id, 'states_no_class with a value or a condition' from r
where states_no_class and (category is not null or lien is not null or instrument_type is not null or issuer_kind is not null
                           or under_category is not null)
union all
select rule_id, 'states nothing and not states_no_class' from r
where not states_no_class and category is null and lien is null and instrument_type is null and issuer_kind is null
