-- Text slice C task C4 (2026-11-29): the class of every position published AFTER corrections, one row per (accession, context_id), with
-- the roll-up to production's six schema fields. A consumer step: it reads the class read (int_text_class_read, positions published before
-- corrections) and the after-corrections entry point (int_class_corrected_page: positions a correction made published, and read-side
-- positions whose instrument text a correction changed, which it reads in place of the read), so it sits on
-- the corrected side (it reads int_row_corrected and int_class_corrected_page). The read side models do not read it.
--   read_by            read            the read side read the position (int_text_class_read)
--                      corrected_page  the after-corrections entry point read it (int_class_corrected_page; no heading is read there)
--                      corrected_text  the after-corrections entry point read it from the corrected instrument text (fix round 1, M6)
--                      none            neither (a gap: test int_class_position_has_category counts it as a position with no category)
--   category, lien, instrument_type, issuer_kind  the published values (macro class_text_read); *_status, *_source, *_grade, *_rule_id of
--                      category; lien_status, instrument_type_status
--   issuer_kind_rollup the issuer kind the roll-up is looked up with: fund_vehicle where a text states it, else company
--   issuer_kind_from   page | label (label_only, ruling 16) | default (company is never read from a text; it is the default, ruling 11)
--   prod_asset_category .. prod_index_classification, rollup_status  from int_class_rollup_resolved on (category, lien, instrument_type,
--                      issuer_kind_rollup), an empty lien or type keyed '(empty)'. rollup_status: complete, undecided, incomplete; null where
--                      there is no category (no roll-up). Production's own values are not read here.
-- A roll-up is a mapping of the read; it is as good as the read and the mapping rows. Agreement with production is task C11.
with pos as (
    select accession, context_id, cik, report_date, is_cash
    from {{ ref('int_row_corrected') }}
    where is_published
)

, read_rows as (
    select r.*, 'read' as read_by from {{ ref('int_text_class_read') }} r
    anti join {{ ref('int_class_corrected_page') }} c on c.accession = r.accession and c.context_id = r.context_id
    where r.is_published
    union all by name
    select c.*
    from {{ ref('int_class_corrected_page') }} c
    -- the corrected entry point is read in place of the read where it has the position
)

, wide as (
    select accession, context_id, any_value(read_by) as read_by
        , any_value(value) filter (where field = 'category') as category
        , any_value(status) filter (where field = 'category') as category_status
        , any_value(source) filter (where field = 'category') as category_source
        , any_value(grade) filter (where field = 'category') as category_grade
        , any_value(rule_id) filter (where field = 'category') as category_rule_id
        , any_value(value) filter (where field = 'lien') as lien
        , any_value(status) filter (where field = 'lien') as lien_status
        , any_value(value) filter (where field = 'instrument_type') as instrument_type
        , any_value(status) filter (where field = 'instrument_type') as instrument_type_status
        , any_value(value) filter (where field = 'issuer_kind') as issuer_kind
        , any_value(source) filter (where field = 'issuer_kind') as issuer_kind_source
    from read_rows
    group by 1, 2
)

select
    p.accession
    , p.context_id
    , p.cik
    , p.report_date
    , p.is_cash
    , coalesce(w.read_by, 'none') as read_by
    , w.category
    , w.category_status
    , w.category_source
    , w.category_grade
    , w.category_rule_id
    , w.lien
    , w.lien_status
    , w.instrument_type
    , w.instrument_type_status
    , w.issuer_kind
    , coalesce(w.issuer_kind, 'company') as issuer_kind_rollup
    , case when w.issuer_kind is null then 'default' when w.issuer_kind_source = 'label' then 'label' else 'page' end as issuer_kind_from
    , r.prod_asset_category
    , r.prod_lien_position
    , r.prod_instrument_type
    , r.prod_asset_class
    , r.prod_exposure_type
    , r.prod_index_classification
    , r.rollup_status
from pos p
left join wide w on w.accession = p.accession and w.context_id = p.context_id
left join {{ ref('int_class_rollup_resolved') }} r
    on r.category = w.category
    and r.lien = coalesce(w.lien, '(empty)')
    and r.read_instrument_type = coalesce(w.instrument_type, '(empty)')
    and r.issuer_kind = coalesce(w.issuer_kind, 'company')
