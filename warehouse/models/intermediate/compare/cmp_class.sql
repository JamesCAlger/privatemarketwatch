-- Text slice C task C11 (2026-11-30): this layer's class against production's, position by position and field by field, with ONE cause for
-- every difference. One row per published position (int_class_corrected, after the class corrections) and production-schema class field
-- (asset_category, lien_position, instrument_type, asset_class, exposure_type, index_classification).
--
-- Basis. Every position int_class_corrected holds (63,785 on 2026-11-30). Production's row is the one cmp_row_set has on both sides on the
-- published basis (side both, basis published), outside the quarters of cmp_excluded_quarter, joined to fact_observation (is_published) on
-- accession and cmp_row_set.production_context_id (else the context id), as cmp_name does. A position with no such row is
-- not_in_production (column not_compared names why: excluded_quarter, one_side, no_production_row): counted, not compared.
-- Values. value_here is int_class_corrected.value with the roll-up's '(empty)' read as empty; null where the roll-up gives undecided.
-- value_production is production's field, trimmed, an empty text read as empty. Production's fields (fact_observation): asset_category_as_read,
-- lien_position_as_read, instrument_type_as_read, asset_class, exposure_type, index_classification.
-- result  equal | differ | empty_here (production has a value, this layer none) | empty_in_production | both_empty | not_in_production
--
-- cause: set on every differ, empty_here and empty_in_production row by TESTS on columns of the row (never a list of ids, never a word test on
-- a text, no fund). Closed list, in this order; the first test that holds gives the cause; tests_matched names every test that holds, so an
-- overlap is visible. Value lists come from seeds: cmp_class_cause_value (value_set, side, field, value) and class_category.family; no class
-- word is written here. "Deciding read field": category for asset_category, asset_class, exposure_type, index_classification; lien for
-- lien_position; instrument_type for instrument_type.
-- Production's code, read only (fix round 1, ruling 37): production's lien is a keyword rule on the issuer name plus the instrument description
-- and on the full identifier, in the order second lien, unsecured, first lien (pipeline/lien_classification.py:81-105; its unsecured words are
-- "unsecured", "subordinat", "mezzanine", lines 55-59), with the staged iXBRL section-header lien as a fallback (pipeline/unified_holdings.py:
-- 1235-1239), kept only where production's index class is DIRECT_LENDING (unified_holdings.py:1364-1365). Production's issuer is FUND where its
-- asset category is FUND, which a word list on the instrument description and the identifier gives ("lp interest", "limited partner",
-- "co-invest", "co-investment", "limited partnership interest", and the word fund: pipeline/classification.py:134-137, 439-447), or, for
-- equity and other, where the issuer name holds "asset management" (within its first characters) or "senior loan program"
-- (pipeline/staging_bdc.py:2742-2753, 1590-1606; classification.py:212-219); its exposure is FUND where the issuer is FUND, after the cash and
-- government checks (classification.py:584-591). This layer's issuer kind is the default company unless the page states a fund vehicle.
--   rollup_undecided          value_here is the undecided marker: int_class_corrected.value is null and the position's roll-up status is
--                             undecided (the C2 roll-up gives no value for this field of a fund vehicle, choice 11; production gives one).
--   production_corrected      int_class_corrected.correction_id is not null: a class correction states this layer's value (applied,
--                             reproduced or absent), and production's value differs from it.
--   class_from_label_only     the deciding read field has status label_only (the label fallback, ruling 16).
--   class_from_unsure_rule    the vocabulary line that gave the deciding read field is on the owner's unsure list
--                             (int_class_text_rule.unsure_other not null; the same test as class_basis unsure_rule of task C10).
--   page_sources_differ       the effective class read holds, for the position and the deciding read field, a cell_differs_from_heading or a
--                             heading_conflict.
--   production_follows_label  the label carries a vocabulary line for the deciding read field (int_text_class_read.label_rule_id, not a
--                             states_no_class line); that line rolled up (int_class_rollup_resolved on the label line's category, else the
--                             position's, the label line's lien and type, the position's issuer kind) gives production's value, which is
--                             held; this layer's value differs. Added in C11 (a group of 43 rows; the plan names the cause).
--   structured_credit_mapping this layer's category is in value_set structured_family (its family in class_category).
--   this_layer_lien_without_production_value  field lien_position and this layer's read lien is in value_set lien_without_production_value
--                             (other_secured, secured_unspecified: they roll up to an empty lien, C2 choice 4), whatever production holds.
--   rollup_drops_lien_for_fund_vehicle  field lien_position, this layer's value empty, the read holds a lien, and the issuer kind used by the
--                             roll-up is in value_set fund_vehicle_issuer (the roll-up gives no lien for a fund-vehicle issuer, C2 section 4
--                             lien rule and choice 8). Added in fix round 1 (ruling 38: these rows were under fund_vehicle_from_page).
--   production_keyword_rule_finds_no_lien  field lien_position, production empty, production's asset category of the position in value_set
--                             production_loan, this layer holds a lien and the lien's source is a heading. Production's keyword rule finds no
--                             lien word in the name, description or identifier, and its header fallback gives none; this layer reads the lien
--                             from a heading (ruling 39; it was production_lien_needs_instrument_words).
--   production_type_empty     field instrument_type, production empty, this layer holds a type.
--   this_layer_type_not_in_production_set  field instrument_type, this layer empty although the read holds a type (the roll-up maps it to
--                             empty), production holds a type.
--   equity_common_against_preferred_rollup  this layer's category is in value_set equity_rolled_up_to_common and production's value is in
--                             value_set production_preferred for the field.
--   production_real_estate    production's value is in value_set production_real_estate for the field. A statement about production only:
--                             any difference with such a production value takes this cause whatever this layer read.
--   The three fund causes fire on asset_category, exposure_type, asset_class and index_classification only (ruling 38). They describe a
--   vocabulary difference: production's issuer is FUND from its word list (above) and its exposure follows; this layer's issuer kind is the
--   default unless the page states a fund vehicle. They read production's exposure_type of the position as the trace of that decision.
--   equity_against_fund_issuer_kind  issuer_kind_from default and production's exposure_type of the position in value_set production_fund;
--                             or (final fix wave, ruling 46) field asset_category, issuer_kind_from default, production's asset category in
--                             value_set production_fund and this layer's rolled-up asset category in value_set equity_asset_category (side
--                             rolled_up): production's word list on the instrument text gave FUND although its exposure stayed DIRECT.
--   fund_vehicle_from_page    issuer_kind_from page and production's exposure_type of the position held and not in value_set production_fund
--                             (DIRECT, or LIQUID: production's cash checks come first).
--   fund_vehicle_equity_keeps_equity_category  field asset_category, issuer kind from the page, production's value is in value_set
--                             production_fund for the field, this layer's value is held and is not (the roll-up keeps an equity asset category
--                             for equity in a fund vehicle, C2 section 4).
--   production_no_signal_fallback  production's value is in value_set production_no_signal for the field (production's fallback where its
--                             keywords find nothing) and this layer holds a value. A statement about production only, like
--                             production_real_estate.
--   page_sources_agree_production_differs  (named old_wrong until the final fix wave, ruling 46) field asset_category, asset_class or
--                             index_classification; this layer's category has status agree or refined (two page sources, heading and cell,
--                             agree, at least at the parent level); both sides hold an asset_category for the position and they differ.
--                             Exactly that and nothing more: no earlier cause took the row; it does not say which side is right.
--   not_yet_explained         anything else. Ceiling per fund, field and cause (dbt_project.yml var cmp_class_max); every row listed in
--                             docs/c11_not_yet_explained.csv.
-- Production is the comparison side only: nothing reads this model (pytest), and no value of production feeds anything else. Agreement with
-- production is consistency, not correctness.
with base as (
    select
        k.accession
        , k.context_id
        , k.cik
        , k.report_date
        , k.field
        , nullif(k.value, '(empty)') as value_here
        , k.value is null as value_is_null
        , k.correction_id
    from {{ ref('int_class_corrected') }} k
)

, compared as (
    select c.accession, c.context_id, coalesce(c.production_context_id, c.context_id) as production_context_id
    from {{ ref('cmp_row_set') }} c
    where c.side = 'both'
      and c.basis = 'published'
      and not exists (
          select 1 from {{ ref('cmp_excluded_quarter') }} x where x.cik = c.cik and x.report_date = c.report_date
      )
)

, row_set as (
    select accession, context_id, bool_or(side = 'both') as on_both_sides
    from {{ ref('cmp_row_set') }}
    where basis = 'published'
    group by 1, 2
)

, prod as (
    select
        accession_number as accession
        , src_context_id as context_id
        , nullif(trim(asset_category_as_read), '') as asset_category
        , nullif(trim(lien_position_as_read), '') as lien_position
        , nullif(trim(instrument_type_as_read), '') as instrument_type
        , nullif(trim(asset_class), '') as asset_class
        , nullif(trim(exposure_type), '') as exposure_type
        , nullif(trim(index_classification), '') as index_classification
    from {{ ref('fact_observation') }}
    where is_published and src_context_id is not null
)

, read_rows as (
    -- the read rows of record, as int_class_position_read takes them: the read side, and the after-corrections entry point in its place
    select r.accession, r.context_id, r.field, r.value, r.source, r.status, r.rule_id, r.label_rule_id
    from {{ ref('int_text_class_read') }} r
    anti join {{ ref('int_class_corrected_page') }} c on c.accession = r.accession and c.context_id = r.context_id
    where r.is_published
    union all
    select accession, context_id, field, value, source, status, rule_id, label_rule_id
    from {{ ref('int_class_corrected_page') }}
)

, read_wide as (
    select
        accession
        , context_id
        , any_value(source) filter (where field = 'lien') as lien_source
        , any_value(rule_id) filter (where field = 'lien') as lien_rule_id
        , any_value(source) filter (where field = 'instrument_type') as instrument_type_source
        , any_value(rule_id) filter (where field = 'instrument_type') as instrument_type_rule_id
        , any_value(label_rule_id) filter (where field = 'category') as category_label_rule_id
        , any_value(label_rule_id) filter (where field = 'lien') as lien_label_rule_id
        , any_value(label_rule_id) filter (where field = 'instrument_type') as instrument_type_label_rule_id
    from read_rows
    group by 1, 2
)

, held_rows as (
    select h.accession, h.context_id, h.field, h.constraint_name
    from {{ ref('int_text_class_held') }} h
    anti join {{ ref('int_class_corrected_page') }} c on c.accession = h.accession and c.context_id = h.context_id
    union all
    select c.accession, c.context_id, c.field, h.constraint_name
    from {{ ref('int_class_corrected_page') }} c
    cross join unnest(c.held) as u(h)
)

, held as (
    select accession, context_id, field, string_agg(distinct constraint_name, ',' order by constraint_name) as held_constraints
    from held_rows
    where constraint_name in ('cell_differs_from_heading', 'heading_conflict')
    group by 1, 2, 3
)

, value_set as (
    select value_set, side, field, value from {{ ref('cmp_class_cause_value') }}
)

, rows_ as (
    select
        b.accession
        , b.context_id
        , b.cik
        , b.report_date
        , b.field
        , b.value_here
        , case b.field
            when 'asset_category' then p.asset_category
            when 'lien_position' then p.lien_position
            when 'instrument_type' then p.instrument_type
            when 'asset_class' then p.asset_class
            when 'exposure_type' then p.exposure_type
            when 'index_classification' then p.index_classification
          end as value_production
        , p.accession is not null as in_production
        , case
            when p.accession is not null then null
            when exists (select 1 from {{ ref('cmp_excluded_quarter') }} x where x.cik = b.cik and x.report_date = b.report_date)
              then 'excluded_quarter'
            when coalesce(rs.on_both_sides, false) then 'no_production_row'
            else 'one_side'
          end as not_compared
        , b.value_is_null
        , b.correction_id
        , q.category
        , q.category_status
        , q.category_source
        , q.category_rule_id
        , q.lien
        , q.lien_status
        , w.lien_source
        , q.instrument_type
        , q.instrument_type_status
        , w.instrument_type_source
        , q.issuer_kind_rollup as issuer_kind
        , q.issuer_kind_from
        , q.rollup_status
        , cc.family as category_family
        -- the deciding read field of this production field, and its status, rule and held constraints
        , case b.field when 'lien_position' then 'lien' when 'instrument_type' then 'instrument_type' else 'category' end as deciding_field
        , case b.field when 'lien_position' then q.lien_status when 'instrument_type' then q.instrument_type_status
            else q.category_status end as deciding_status
        , case b.field when 'lien_position' then w.lien_rule_id when 'instrument_type' then w.instrument_type_rule_id
            else q.category_rule_id end as deciding_rule_id
        , h.held_constraints
        , case when not coalesce(lr.states_no_class, false) then lr.rule_id end as label_rule_id
        , lr.text_printed as label_text
        -- the label's vocabulary line rolled up with the position's issuer kind (the label's category, else the position's)
        , nullif(case b.field
            when 'asset_category' then lu.prod_asset_category
            when 'lien_position' then lu.prod_lien_position
            when 'instrument_type' then lu.prod_instrument_type
            when 'asset_class' then lu.prod_asset_class
            when 'exposure_type' then lu.prod_exposure_type
            when 'index_classification' then lu.prod_index_classification
          end, '(empty)') as label_value_rolled_up
        , tr.text_printed as category_text
        , dr.text_printed as deciding_text
        , p.asset_category as production_asset_category
        , p.exposure_type as production_exposure_type
        , ac.value_here as asset_category_here
    from base b
    join {{ ref('int_class_position') }} q on q.accession = b.accession and q.context_id = b.context_id
    left join compared c on c.accession = b.accession and c.context_id = b.context_id
    left join prod p on p.accession = b.accession and p.context_id = c.production_context_id
    left join row_set rs on rs.accession = b.accession and rs.context_id = b.context_id
    left join read_wide w on w.accession = b.accession and w.context_id = b.context_id
    left join {{ ref('class_category') }} cc on cc.value = q.category
    left join held h
        on h.accession = b.accession and h.context_id = b.context_id
        and h.field = case b.field when 'lien_position' then 'lien' when 'instrument_type' then 'instrument_type' else 'category' end
    left join {{ ref('int_class_text_rule') }} tr on tr.rule_id = q.category_rule_id
    left join {{ ref('int_class_text_rule') }} dr
        on dr.rule_id = case b.field when 'lien_position' then w.lien_rule_id when 'instrument_type' then w.instrument_type_rule_id
                             else q.category_rule_id end
    left join {{ ref('int_class_text_rule') }} lr
        on lr.rule_id = case b.field when 'lien_position' then w.lien_label_rule_id
                                     when 'instrument_type' then w.instrument_type_label_rule_id
                                     else w.category_label_rule_id end
    left join {{ ref('int_class_rollup_resolved') }} lu
        on lu.category = coalesce(nullif(lr.category, ''), q.category)
        and lu.lien = coalesce(nullif(lr.lien, ''), '(empty)')
        and lu.read_instrument_type = coalesce(nullif(lr.instrument_type, ''), '(empty)')
        and lu.issuer_kind = q.issuer_kind_rollup
    left join base ac on ac.accession = b.accession and ac.context_id = b.context_id and ac.field = 'asset_category'
)

, parts as (
    select
        r.*
        , case
            when not in_production then 'not_in_production'
            when value_here is null and value_production is null then 'both_empty'
            when value_here is null then 'empty_here'
            when value_production is null then 'empty_in_production'
            when value_here = value_production then 'equal'
            else 'differ'
          end as result
        , exists (select 1 from {{ ref('int_class_text_rule') }} u where u.rule_id = r.deciding_rule_id and u.unsure_other is not null)
            as deciding_rule_unsure
        , exists (select 1 from value_set v where v.value_set = 'structured_family' and v.side = 'family' and v.value = r.category_family)
            as in_structured_family
        , exists (select 1 from value_set v where v.value_set = 'lien_without_production_value' and v.side = 'lien' and v.value = r.lien)
            as lien_without_production_value
        , exists (select 1 from value_set v where v.value_set = 'equity_rolled_up_to_common' and v.side = 'category' and v.value = r.category)
            as category_rolled_up_to_common
        , exists (select 1 from value_set v where v.value_set = 'production_preferred' and v.side = 'production'
                  and v.field = r.field and v.value = r.value_production) as production_preferred
        , exists (select 1 from value_set v where v.value_set = 'production_real_estate' and v.side = 'production'
                  and v.field = r.field and v.value = r.value_production) as production_real_estate
        , exists (select 1 from value_set v where v.value_set = 'production_fund' and v.side = 'production'
                  and v.field = 'exposure_type' and v.value = r.production_exposure_type) as production_exposure_fund
        , exists (select 1 from value_set v where v.value_set = 'production_fund' and v.side = 'production'
                  and v.field = r.field and v.value = r.value_production) as production_value_fund
        , exists (select 1 from value_set v where v.value_set = 'production_fund' and v.side = 'production'
                  and v.field = r.field and v.value = r.value_here) as here_value_fund
        , exists (select 1 from value_set v where v.value_set = 'equity_asset_category' and v.side = 'rolled_up'
                  and v.field = 'asset_category' and v.value = r.value_here) as here_asset_category_equity
        , exists (select 1 from value_set v where v.value_set = 'production_no_signal' and v.side = 'production'
                  and v.field = r.field and v.value = r.value_production) as production_no_signal
        , exists (select 1 from value_set v where v.value_set = 'production_loan' and v.side = 'production'
                  and v.field = 'asset_category' and v.value = r.production_asset_category) as production_asset_category_loan
        , exists (select 1 from value_set v where v.value_set = 'fund_vehicle_issuer' and v.side = 'issuer_kind' and v.value = r.issuer_kind)
            as issuer_is_fund_vehicle
        , r.field in ('asset_category', 'exposure_type', 'asset_class', 'index_classification') as fund_cause_field
    from rows_ r
)

, tests as (
    select
        p.*
        , coalesce(value_is_null and rollup_status = 'undecided', false) as t_rollup_undecided
        , correction_id is not null as t_production_corrected
        , coalesce(deciding_status = 'label_only', false) as t_label_only
        , deciding_rule_unsure as t_unsure_rule
        , held_constraints is not null as t_page_sources_differ
        , coalesce(label_rule_id is not null and label_value_rolled_up is not null and label_value_rolled_up = value_production
                   and value_here is distinct from value_production, false) as t_follows_label
        , in_structured_family as t_structured
        , coalesce(field = 'lien_position' and lien_without_production_value, false) as t_lien_without_production_value
        , coalesce(field = 'lien_position' and value_here is null and lien is not null and issuer_is_fund_vehicle, false)
            as t_rollup_drops_lien
        , coalesce(field = 'lien_position' and value_production is null and production_asset_category_loan and value_here is not null
                   and lien_source = 'heading', false) as t_keyword_rule_no_lien
        , coalesce(field = 'instrument_type' and value_production is null and value_here is not null, false) as t_type_empty
        , coalesce(field = 'instrument_type' and value_here is null and instrument_type is not null and value_production is not null, false)
            as t_type_not_in_set
        , category_rolled_up_to_common and production_preferred as t_common_against_preferred
        , production_real_estate as t_real_estate
        , coalesce(fund_cause_field and issuer_kind_from = 'default'
                   and (production_exposure_fund
                        or (field = 'asset_category' and production_value_fund and here_asset_category_equity)), false) as t_fund_default
        , coalesce(fund_cause_field and issuer_kind_from = 'page' and production_exposure_type is not null and not production_exposure_fund, false)
            as t_fund_page
        , coalesce(field = 'asset_category' and issuer_kind_from = 'page' and production_value_fund and value_here is not null
                   and not here_value_fund, false) as t_fund_equity_category
        , coalesce(production_no_signal and value_here is not null, false) as t_no_signal
        , coalesce(field in ('asset_category', 'asset_class', 'index_classification') and category_status in ('agree', 'refined')
                   and asset_category_here is not null and production_asset_category is not null
                   and asset_category_here <> production_asset_category, false) as t_page_sources_agree
    from parts p
)

select
    accession
    , context_id
    , field
    , cik
    , report_date
    , value_here
    , value_production
    , result
    , case
        when result not in ('differ', 'empty_here', 'empty_in_production') then null
        when t_rollup_undecided then 'rollup_undecided'
        when t_production_corrected then 'production_corrected'
        when t_label_only then 'class_from_label_only'
        when t_unsure_rule then 'class_from_unsure_rule'
        when t_page_sources_differ then 'page_sources_differ'
        when t_follows_label then 'production_follows_label'
        when t_structured then 'structured_credit_mapping'
        when t_lien_without_production_value then 'this_layer_lien_without_production_value'
        when t_rollup_drops_lien then 'rollup_drops_lien_for_fund_vehicle'
        when t_keyword_rule_no_lien then 'production_keyword_rule_finds_no_lien'
        when t_type_empty then 'production_type_empty'
        when t_type_not_in_set then 'this_layer_type_not_in_production_set'
        when t_common_against_preferred then 'equity_common_against_preferred_rollup'
        when t_real_estate then 'production_real_estate'
        when t_fund_default then 'equity_against_fund_issuer_kind'
        when t_fund_page then 'fund_vehicle_from_page'
        when t_fund_equity_category then 'fund_vehicle_equity_keeps_equity_category'
        when t_no_signal then 'production_no_signal_fallback'
        when t_page_sources_agree then 'page_sources_agree_production_differs'
        else 'not_yet_explained'
      end as cause
    , case when result in ('differ', 'empty_here', 'empty_in_production') then array_to_string(list_filter([
        case when t_rollup_undecided then 'rollup_undecided' end
        , case when t_production_corrected then 'production_corrected' end
        , case when t_label_only then 'class_from_label_only' end
        , case when t_unsure_rule then 'class_from_unsure_rule' end
        , case when t_page_sources_differ then 'page_sources_differ' end
        , case when t_follows_label then 'production_follows_label' end
        , case when t_structured then 'structured_credit_mapping' end
        , case when t_lien_without_production_value then 'this_layer_lien_without_production_value' end
        , case when t_rollup_drops_lien then 'rollup_drops_lien_for_fund_vehicle' end
        , case when t_keyword_rule_no_lien then 'production_keyword_rule_finds_no_lien' end
        , case when t_type_empty then 'production_type_empty' end
        , case when t_type_not_in_set then 'this_layer_type_not_in_production_set' end
        , case when t_common_against_preferred then 'equity_common_against_preferred_rollup' end
        , case when t_real_estate then 'production_real_estate' end
        , case when t_fund_default then 'equity_against_fund_issuer_kind' end
        , case when t_fund_page then 'fund_vehicle_from_page' end
        , case when t_fund_equity_category then 'fund_vehicle_equity_keeps_equity_category' end
        , case when t_no_signal then 'production_no_signal_fallback' end
        , case when t_page_sources_agree then 'page_sources_agree_production_differs' end
      ], x -> x is not null), ',') end as tests_matched
    , not_compared
    , category
    , category_family
    , category_status
    , category_source
    , category_rule_id
    , category_text
    , lien
    , lien_status
    , lien_source
    , instrument_type
    , instrument_type_status
    , instrument_type_source
    , issuer_kind
    , issuer_kind_from
    , rollup_status
    , deciding_field
    , deciding_status
    , deciding_rule_id
    , deciding_text
    , label_rule_id
    , label_text
    , label_value_rolled_up
    , held_constraints
    , correction_id
    , asset_category_here
    , production_asset_category
    , production_exposure_type
from tests
