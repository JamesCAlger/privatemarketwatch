-- C11: per fund and field, positions, compared, equal, differ, empty either side, both empty, not in production; and the two agreement
-- shares: strict = (equal + both_empty) / compared; after set-aside = (equal + both_empty + rows whose cause is a definitional choice
-- numbered in docs/c2_value_lists.md) / compared. Set aside (choice): rollup_undecided (11), structured_credit_mapping (3, 7),
-- this_layer_lien_without_production_value (4), rollup_drops_lien_for_fund_vehicle (8; fix round 1), this_layer_type_not_in_production_set (14), equity_common_against_preferred_rollup (9, 15),
-- equity_against_fund_issuer_kind (10), fund_vehicle_equity_keeps_equity_category (11, 12). Agreement is consistency, not correctness.
select cik, field
    , count(*) positions
    , count(*) filter (where result <> 'not_in_production') compared
    , count(*) filter (where result = 'equal') equal
    , count(*) filter (where result = 'differ') differ
    , count(*) filter (where result = 'empty_here') empty_here
    , count(*) filter (where result = 'empty_in_production') empty_in_production
    , count(*) filter (where result = 'both_empty') both_empty
    , count(*) filter (where result = 'not_in_production') not_in_production
    , round(100.0 * count(*) filter (where result in ('equal', 'both_empty'))
            / nullif(count(*) filter (where result <> 'not_in_production'), 0), 2) strict_pct
    , round(100.0 * count(*) filter (where result in ('equal', 'both_empty') or cause in ('rollup_undecided', 'structured_credit_mapping',
            'this_layer_lien_without_production_value', 'rollup_drops_lien_for_fund_vehicle', 'this_layer_type_not_in_production_set', 'equity_common_against_preferred_rollup',
            'equity_against_fund_issuer_kind', 'fund_vehicle_equity_keeps_equity_category'))
            / nullif(count(*) filter (where result <> 'not_in_production'), 0), 2) after_set_aside_pct
from cmp_class
group by cik, field
order by cik, case field when 'asset_category' then 1 when 'lien_position' then 2 when 'instrument_type' then 3 when 'asset_class' then 4
    when 'exposure_type' then 5 else 6 end
