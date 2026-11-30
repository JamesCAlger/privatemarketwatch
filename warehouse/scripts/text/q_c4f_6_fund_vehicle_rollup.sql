-- C4 fix round 1 (review I2): positions with a page or label issuer kind fund_vehicle, per fund, roll-up status, category, lien, type
-- and production's asset_category and exposure_type from the roll-up
select cik, rollup_status, category, lien, instrument_type, prod_asset_category, prod_exposure_type, count(*) n
from int_class_position where issuer_kind_from <> 'default' group by all order by 1, n desc
