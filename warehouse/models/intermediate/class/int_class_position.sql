-- Text slice C task C4 (2026-11-29), extended in task C10: the class of every position published after corrections, one row per
-- (accession, context_id): int_class_position_read (the read, with its roll-up to production's six schema fields) plus the ONE class
-- correction that changes more than its own field, the issuer category. Where an applied correction (int_correction_class, outcome applied,
-- field_row issuer_kind) says the issuer is a fund vehicle (or a company), the position's issuer kind is that kind, issuer_kind_from is
-- correction, and the roll-up is looked up again with it (int_class_rollup_resolved on category, lien, instrument_type, issuer kind). The
-- other six fields are not corrected here: int_class_corrected applies those corrections and the effect of this one.
-- An issuer correction reproduced by the printed-text basis still takes effect when the effective read disagrees. If the
-- effective read also reproduces it, the read's issuer and provenance stand. The screen rejects conflicting corrections.
-- Lineage (cycle guard): int_correction_class reads int_class_read_basis, not int_class_position_read nor this model; this model reads
-- int_correction_class. The read side models (int_text_class_*) have no path to it.
-- Columns: those of int_class_position_read, with issuer_kind and issuer_kind_rollup after the correction, issuer_kind_from page | label |
-- default | correction, issuer_kind_correction_id (the effective correction, else null), issuer_kind_correction_outcome_key
-- (the correction's recorded outcome on the printed-text basis), and the roll-up fields looked up with the issuer kind
-- used. The read's fund-vehicle step (owner ruling of 2026-11-30, HANDOFF ruling 56) fires on a PAGE-stated fund vehicle only: an applied
-- issuer-kind correction does not turn an equity category into fund_interest here. A roll-up is a mapping of the read; it is as good as the read and the mapping rows. Agreement with production is task C11.
-- Slice 6 S2 follow-up (2026-12-14, owner ruling: every value names the rule that gave it): prod_asset_category_rule_id ..
-- prod_index_classification_rule_id, the class_rollup rule (seed class_rollup, int_class_rollup_resolved) that gave each of the six
-- values, looked up with the same keys as the value. Null where the value is null (no roll-up, incomplete). New columns only.
with corr as (
    select c.accession, c.context_id, c.correction_id, c.value_after as issuer_kind, c.outcome_key
    from {{ ref('int_correction_class') }} c
    join {{ ref('int_class_position_read') }} p on p.accession = c.accession and p.context_id = c.context_id
    where c.field_row = 'issuer_kind'
      and (c.outcome_key like 'applied|%'
           or (c.outcome_key = 'no_op|reproduced_by_read' and c.value_after is distinct from p.issuer_kind_rollup))
    qualify row_number() over (
        partition by c.accession, c.context_id order by (c.outcome_key like 'applied|%') desc, c.correction_id
    ) = 1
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
        , c.outcome_key as issuer_kind_correction_outcome_key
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
    , r.prod_asset_category_rule_id
    , r.prod_lien_position_rule_id
    , r.prod_instrument_type_rule_id
    , r.prod_asset_class_rule_id
    , r.prod_exposure_type_rule_id
    , r.prod_index_classification_rule_id
from base b
left join {{ ref('int_class_rollup_resolved') }} r
    on r.category = b.category
    and r.lien = coalesce(b.lien, '(empty)')
    and r.read_instrument_type = coalesce(b.instrument_type, '(empty)')
    and r.issuer_kind = b.issuer_kind_rollup
