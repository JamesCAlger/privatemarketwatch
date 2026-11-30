-- Text slice C task C4 (2026-11-29), extended in task C10: the class of every position published after corrections, one row per
-- (accession, context_id): int_class_position_read (the read, with its roll-up to production's six schema fields) plus the ONE class
-- correction that changes more than its own field, the issuer category. Where an applied correction (int_correction_class, outcome applied,
-- field_row issuer_kind) says the issuer is a fund vehicle (or a company), the position's issuer kind is that kind, issuer_kind_from is
-- correction, and the roll-up is looked up again with it (int_class_rollup_resolved on category, lien, instrument_type, issuer kind). The
-- other six fields are not corrected here: int_class_corrected applies those corrections and the effect of this one.
-- A correction that agrees with the read (no_op reproduced_by_read) changes nothing here. A position with two applied issuer-kind
-- corrections of different values cannot occur: the screen rejects the conflict.
-- Lineage (cycle guard): int_correction_class reads int_class_read_basis, not int_class_position_read nor this model; this model reads
-- int_correction_class. The read side models (int_text_class_*) have no path to it.
-- Columns: those of int_class_position_read, with issuer_kind and issuer_kind_rollup after the correction, issuer_kind_from page | label |
-- default | correction, issuer_kind_correction_id (the applied correction, else null), and the roll-up fields looked up with the issuer kind
-- used. The read's fund-vehicle step (owner ruling of 2026-11-30, HANDOFF ruling 56) fires on a PAGE-stated fund vehicle only: an applied
-- issuer-kind correction does not turn an equity category into fund_interest here. A roll-up is a mapping of the read; it is as good as the read and the mapping rows. Agreement with production is task C11.
with corr as (
    select accession, context_id, min(correction_id) as correction_id, min(value_after) as issuer_kind
    from {{ ref('int_correction_class') }}
    where field_row = 'issuer_kind' and outcome_key like 'applied|%'
    group by 1, 2
)

, base as (
    select
        p.accession, p.context_id, p.cik, p.report_date, p.is_cash, p.read_by
        , p.category, p.category_status, p.category_source, p.category_grade, p.category_rule_id, p.category_fund_vehicle_step_from
        , p.lien, p.lien_status, p.instrument_type, p.instrument_type_status
        , coalesce(c.issuer_kind, p.issuer_kind) as issuer_kind
        , coalesce(c.issuer_kind, p.issuer_kind_rollup) as issuer_kind_rollup
        , case when c.correction_id is not null then 'correction' else p.issuer_kind_from end as issuer_kind_from
        , c.correction_id as issuer_kind_correction_id
    from {{ ref('int_class_position_read') }} p
    left join corr c on c.accession = p.accession and c.context_id = p.context_id
)

select
    b.*
    , r.prod_asset_category
    , r.prod_lien_position
    , r.prod_instrument_type
    , r.prod_asset_class
    , r.prod_exposure_type
    , r.prod_index_classification
    , r.rollup_status
from base b
left join {{ ref('int_class_rollup_resolved') }} r
    on r.category = b.category
    and r.lien = coalesce(b.lien, '(empty)')
    and r.read_instrument_type = coalesce(b.instrument_type, '(empty)')
    and r.issuer_kind = b.issuer_kind_rollup
