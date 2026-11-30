-- Text slice C task C10 (2026-11-29): the class read each class correction is tested against, rolled up to production's six schema fields.
-- One row per position published after corrections (int_row_corrected is_published). The same read as int_class_position_read, with ONE
-- difference: no name correction enters it. int_class_position_read reads int_class_corrected_page, which reads int_name_corrected, which reads
-- int_correction_application, which takes the class outcomes from int_correction_class; a class correction cannot be tested against a read
-- that sits below its own outcome (a cycle). So the read here is the read before any name correction:
--   read            positions the read side read (int_text_class_read), from the printed instrument text, the headings and the label
--   corrected_page  positions a correction made published that the read side has no row for (int_name_corrected_page_cell): the same macro
--                   (class_text_read) on the instrument text of their printed row, no heading (as int_class_corrected_page), the label's
--                   instrument part. NOT the name-corrected text.
-- Where a name correction changed a position's instrument text (read_by corrected_text in int_class_position_read), this basis keeps the
-- read of the printed text. The difference between this basis and int_class_position_read is listed by scripts/text/q_c10_8_basis_vs_read.sql.
-- Columns: those of int_class_position_read that int_correction_class needs, and the status of each rolled-up field
-- (status_<field>: value, undecided or no_rule: from int_class_rollup_resolved) so that a roll-up that cannot decide a field is told from one that
-- decided it is empty; and the roll-up rule that decided each field (rule_<field>), so that int_correction_class can tell a field that follows
-- only from the default issuer kind (fix round 1: class_basis default).
-- Fix round 1 (review finding 3): this basis differs from int_class_position_read on 32 positions read from a corrected instrument text: 24 in
-- the read's own fields and 8 after the roll-up. Test int_class_read_basis_not_a_correction_target (error, 0) fails if a class correction
-- targets one of them. A mapping of the read, as good as the read and the mapping rows. Agreement with a correction is consistency, not correctness.
with target as (
    select c.accession, c.context_id
    from {{ ref('int_name_corrected_page_cell') }} c
)

, pos as (
    select r.accession, r.context_id, r.cik, r.report_date, r.is_published, r.is_cash
    from {{ ref('int_row_corrected') }} r
    where r.is_published
)

, cpos as (
    select p.* from pos p semi join target t on t.accession = p.accession and t.context_id = p.context_id
)

, cell as (
    select c.accession, c.context_id, c.instrument_text as text
    from {{ ref('int_name_corrected_page_cell') }} c
)

, heading as (
    select h.accession, h.context_id, h.heading_rank, h.distance_rows, h.text
    from {{ ref('int_position_heading') }} h
    semi join target t on t.accession = h.accession and t.context_id = h.context_id
)

, label as (
    select accession, context_id, text from {{ ref('int_label_part') }} where part = 'instrument_text'
)

, class_read as (
    select * from {{ class_text_read('cpos', 'cell', 'heading', 'label') }}
)

, read_rows as (
    select r.*, 'read' as read_by from {{ ref('int_text_class_read') }} r
    anti join target t on t.accession = r.accession and t.context_id = r.context_id
    where r.is_published
    union all by name
    select c.*, 'corrected_page' as read_by from class_read c
)

, wide as (
    select * from {{ class_position_wide('read_rows') }}
)

select
    p.accession
    , p.context_id
    , p.cik
    , p.report_date
    , coalesce(w.read_by, 'none') as read_by
    , w.category
    , w.category_source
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
    , r.prod_asset_category_status as status_asset_category
    , r.prod_lien_position_status as status_lien_position
    , r.prod_instrument_type_status as status_instrument_type
    , r.prod_asset_class_status as status_asset_class
    , r.prod_exposure_type_status as status_exposure_type
    , r.prod_index_classification_status as status_index_classification
    , r.prod_asset_category_rule_id as rule_asset_category
    , r.prod_lien_position_rule_id as rule_lien_position
    , r.prod_instrument_type_rule_id as rule_instrument_type
    , r.prod_asset_class_rule_id as rule_asset_class
    , r.prod_exposure_type_rule_id as rule_exposure_type
    , r.prod_index_classification_rule_id as rule_index_classification
    , r.rollup_status
from pos p
left join wide w on w.accession = p.accession and w.context_id = p.context_id
left join {{ ref('int_class_rollup_resolved') }} r
    on r.category = w.category
    and r.lien = coalesce(w.lien, '(empty)')
    and r.read_instrument_type = coalesce(w.instrument_type, '(empty)')
    and r.issuer_kind = coalesce(w.issuer_kind, 'company')
