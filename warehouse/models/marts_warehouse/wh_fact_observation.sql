-- Slice 6 S3 (2026-12-14; spec 2.2, plan S3): the warehouse's own observation mart. One row per published position, one fund, one
-- report date, from int_observation alone: the warehouse's values, never production's (no column of production, no position_id; the
-- warehouse has no position identity until slice 9, so the key is accession_number and src_context_id).
-- A column takes the name of fact_observation's column where the meaning is the same (docs/marts_columns.md), so that the two can be
-- compared later; where the meaning is not production's (the warehouse's own extra fields), the field's own name is kept. Nothing is
-- derived here. fact_observation and the other marts built from production are not changed.
select
    accession as accession_number
    , context_id as src_context_id
    , cik
    , report_date
    , fair_value
    , cost as cost_reported
    , cost_currency
    , principal_amount
    , principal_amount_currency
    , principal_amount_usd
    , principal_fx_rate
    , shares as shares_held
    , pct_of_net_assets as pct_of_net_assets_reported
    , interest_rate
    , interest_rate_kind
    , interest_rate_cash
    , pik_rate
    , spread as basis_spread
    , maturity_date
    , maturity_precision
    , nonaccrual_status
    , non_qualifying
    , commitment_status
    , issuer as issuer_name_as_filed
    , instrument_text as instrument_description
    , industry_text as industry_as_filed
    , industry_filled
    , asset_category as asset_category_as_read
    , lien_position as lien_position_as_read
    , instrument_type as instrument_type_as_read
    , index_classification
    , exposure_type
    , asset_class
    , gics_sector as gics_sector_as_read
    , gics_industry_group as gics_industry_group_as_read
    , gics_sub_industry as gics_sub_industry_as_read
    , fields_unresolved
from {{ ref('int_observation') }}
