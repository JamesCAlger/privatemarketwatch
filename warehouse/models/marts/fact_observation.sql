select
    -- keys
    h.row_id,
    h.cik,
    h.report_date,
    h.accession_number,
    h.position_id,
    h.entity_id,
    h.accounting_scope_id,
    h.accounting_record_class <> 'underlying_schedule' as is_published,
    -- A cash or cash-equivalent line on the schedule (money-market fund, treasury bill held as cash).
    -- Kept and published; tagged so a total can be taken with or without it.
    coalesce(upper(h.asset_category) = 'CASH', false)  as is_cash,
    -- value
    h.fair_value,
    h.cost_reported,
    h.cost,
    c.cost_method = 'not_filed'                        as cost_is_proxy,
    h.principal_amount,
    h.principal_amount_currency,
    h.principal_amount_usd,
    h.principal_fx_status,
    h.shares_held,
    -- share of net assets
    h.pct_of_net_assets                                as pct_of_net_assets_reported,
    h.pct_of_net_assets_calculated,
    -- rate
    h.interest_rate,
    h.interest_rate_kind,
    h.interest_rate_reported,
    h.interest_rate_cash,
    h.pik_rate,
    h.basis_spread,
    h.basis_spread_kind,
    h.reference_rate_type,
    h.reference_rate_source,
    h.coupon_type,
    -- maturity
    h.maturity_date,
    h.maturity_precision,
    -- status
    h.nonaccrual_status,
    h.nonaccrual_footnote,
    h.nonaccrual_dimension,
    p.pik_current_status,
    p.pik_terms_flag,
    -- as filed
    h.issuer_name                                      as issuer_name_as_filed,
    h.instrument_description,
    h.extracted_industry                               as industry_as_filed,
    h.bdc_investment_identifier                        as source_identifier,
    h.src_context_id,
    -- class and sector, as read this quarter
    h.asset_category                                   as asset_category_as_read,
    h.lien_position                                    as lien_position_as_read,
    h.instrument_type                                  as instrument_type_as_read,
    h.index_classification,
    h.exposure_type,
    h.asset_class,
    h.gics_sector                                      as gics_sector_as_read,
    h.gics_sub_industry                                as gics_sub_industry_as_read,
    -- flag
    h.corrected_fields is not null                     as has_correction,
    -- Text slice I task I8 (2026-12-07; controller ruling 2026-12-07: the fact's rows are production's; warehouse industry
    -- columns are joined on with the prefix wh_). The warehouse's reading of the same filing, joined on accession and
    -- context id to its published position after corrections (one row per key in each model; test
    -- fact_observation_wh_join_one_match). Null where the production row has no warehouse position (wh_position_matched
    -- false). Warehouse positions with no production row are not in this fact. Production's own industry and sectors are
    -- industry_as_filed, gics_sector_as_read and gics_sub_industry_as_read above.
    wi.accession is not null                           as wh_position_matched,
    wi.industry_text                                   as wh_industry_text,
    wi.industry_filled                                 as wh_industry_filled,
    wr.industry_fill_source                            as wh_industry_fill_source,
    wi.grade                                           as wh_industry_grade,
    case when wi.grade = 'checked' then wr.checked_by end as wh_industry_checked_by,
    wg.text_gics_sector                                as wh_text_gics_sector,
    wg.text_gics_industry_group                        as wh_text_gics_industry_group,
    wg.text_gics_sub_industry                          as wh_text_gics_sub_industry,
    wg.gics_status                                     as wh_text_gics_status,
    wg.draft_source                                    as wh_text_gics_draft_source,
    wc.company_gics_sector                             as wh_company_gics_sector,
    wc.company_gics_industry_group                     as wh_company_gics_industry_group,
    wc.company_gics_sub_industry                       as wh_company_gics_sub_industry,
    wc.company_status                                  as wh_company_gics_status,
    wc.company_gics_source                             as wh_company_gics_source,
    -- text slice F task F7 (2026-12-10): the warehouse's reading of the position's footnotes. Beside production's
    -- nonaccrual_status, never in its place.
    wn.nonaccrual_status                               as wh_nonaccrual_status,
    wn.grade                                           as wh_nonaccrual_grade,
    wn.accruing_basis                                  as wh_nonaccrual_accruing_basis,
    case when wn.accession is not null then wq.accession is not null end as wh_non_qualifying,
    wq.grade                                           as wh_non_qualifying_grade
from {{ ref('stg_holdings') }} h
left join {{ ref('stg_position_pik_status') }} p
       on p.cik = h.cik and p.report_date = h.report_date and p.position_id = h.position_id
left join {{ ref('stg_cost_donor_audit') }} c
       on c.row_id = h.row_id
left join {{ ref('int_industry_corrected') }} wi
       on wi.accession = h.accession_number and wi.context_id = h.src_context_id
left join {{ ref('int_industry_read') }} wr
       on wr.accession = h.accession_number and wr.context_id = h.src_context_id
left join {{ ref('int_industry_gics') }} wg
       on wg.accession = h.accession_number and wg.context_id = h.src_context_id
left join {{ ref('int_industry_company_gics') }} wc
       on wc.accession = h.accession_number and wc.context_id = h.src_context_id
left join {{ ref('int_position_nonaccrual') }} wn
       on wn.accession = h.accession_number and wn.context_id = h.src_context_id
left join {{ ref('int_position_status') }} wq
       on wq.accession = h.accession_number and wq.context_id = h.src_context_id and wq.status_code = 'non_qualifying'
