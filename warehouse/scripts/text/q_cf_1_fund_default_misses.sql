-- Final fix wave (ruling 46): asset_category rows where production holds FUND and this layer's issuer kind is the default, but the cause is
-- not equity_against_fund_issuer_kind (that test needs production's EXPOSURE to be FUND). Per cause, this layer's value, production's exposure.
select cik, cause, value_here, value_production, production_exposure_type, category, count(*) as n_rows,
       string_agg(distinct accession || '|' || context_id, '; ') as positions
from cmp_class
where field = 'asset_category' and value_production = 'FUND' and issuer_kind_from = 'default'
  and result in ('differ', 'empty_here', 'empty_in_production')
group by all order by n_rows desc
