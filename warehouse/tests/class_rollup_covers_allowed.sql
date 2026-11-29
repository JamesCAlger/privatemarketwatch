-- Text slice C task C2: every allowed combination (macro class_rollup_combinations: a lien only with a debt category,
-- fund_interest only with a fund-vehicle issuer) has a best rule for each of the six target fields (asset_category,
-- lien_position, instrument_type, asset_class, exposure_type, index_classification). A best rule may be 'undecided'
-- (production decides the field from a fund's name); it still counts as covered, because the gap is stated in the seed.
-- Returns each allowed combination and field with no rule. Ceiling 0: a combination with no rule would leave a read
-- position with no roll-up and no reason.
with combo as (
    select * from {{ class_rollup_combinations() }} where is_allowed
)
, field as (
    select * from (values ('asset_category'), ('lien_position'), ('instrument_type'), ('asset_class'),
                          ('exposure_type'), ('index_classification')) as f(target_field)
)
, best as (
    select distinct combo_id, target_field from {{ class_rollup_match('combo') }} m where m.is_best
)
select c.combo_id, f.target_field
from combo c cross join field f
left join best b on b.combo_id = c.combo_id and b.target_field = f.target_field
where b.combo_id is null
