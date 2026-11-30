-- C11: the definitional causes split by the read category and field (which owner choice of docs/c2_value_lists.md would move them)
select cause, category, field, count(*) n, count(distinct accession || context_id) positions
from cmp_class
where cause in ('structured_credit_mapping', 'equity_common_against_preferred_rollup', 'rollup_undecided', 'equity_against_fund_issuer_kind',
                'fund_vehicle_equity_keeps_equity_category', 'this_layer_lien_without_production_value', 'rollup_drops_lien_for_fund_vehicle', 'fund_vehicle_from_page',
                'production_keyword_rule_finds_no_lien')
group by all
order by cause, n desc
