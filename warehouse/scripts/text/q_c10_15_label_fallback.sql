-- C10 fix round 1 (item 5): the label fallback for the instrument type, consistency only. Published positions whose instrument type has status label_only
-- (int_class_position_read), against production's type (fact_observation.instrument_type_as_read, joined on accession and src_context_id, published) and
-- this layer's rolled-up type. Per fund: production holds the same type; both empty; production empty and this layer holds a type; production holds a
-- different type; no production row. Production's types may themselves come from the label or from corrections: consistency, not correctness.
with p as (select * from int_class_position_read where instrument_type_status = 'label_only'),
j as (
    select p.cik, p.prod_instrument_type as mine, f.instrument_type_as_read as prod, f.row_id is not null as has_f
    from p left join fact_observation f on f.accession_number = p.accession and f.src_context_id = p.context_id and f.is_published
)
select coalesce(cik, 'all') as cik, count(*) as label_only_positions
    , sum((has_f and coalesce(prod, '') <> '' and prod = mine)::int) as production_same_type
    , sum((has_f and coalesce(prod, '') = '' and mine = '(empty)')::int) as both_empty
    , sum((has_f and coalesce(prod, '') = '' and mine <> '(empty)')::int) as production_empty_layer_holds_type
    , sum((has_f and coalesce(prod, '') <> '' and prod <> coalesce(mine, ''))::int) as production_different_type
    , sum((not has_f)::int) as no_production_row
from j group by rollup(cik) order by 1
