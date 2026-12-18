-- Text slice C task C10 (2026-11-29): the class corrections (asset_category, instrument_type, lien_position, issuer_category,
-- index_classification, asset_class, exposure_type) as a TEST SET for the class read, then decided. One row per correction target that passes
-- int_correction_screen at step class (seed correction_field), same grain as the screen (correction_id, accession, context_id).
-- int_correction_application takes the outcome of each row from here (pattern of int_correction_name, task L8).
--
-- A correction is written in PRODUCTION's schema (LOAN, First Lien, Term Loan, FUND, ...). This layer's class fields are finer (category,
-- lien, instrument_type, issuer_kind). So a correction is compared with the ROLLED-UP value of the read for that position and field
-- (int_class_read_basis: production's six fields from int_class_rollup_resolved), never with the read's own field. issuer_category is compared
-- with the issuer kind the roll-up was looked up with (company where the read states none): seed class_issuer_category maps CORPORATE to
-- company and FUND to fund_vehicle. The read's own fields are listed beside the correction (read_category, read_lien, read_instrument_type,
-- read_issuer_kind) so that a reader sees WHY a read differs.
-- Lineage: this model reads int_class_read_basis, not int_class_position_read. int_class_position_read reads int_class_corrected_page, which reads
-- int_name_corrected, which reads int_correction_application, which reads this model. The basis is the same read without any name correction.
-- int_class_position reads this model (the issuer-kind correction); the class read models (int_text_class_*) have no path to it.
--
-- value_before     the read's rolled-up value of the field on the position; null where there is none ('(empty)' is the roll-up's value for an
--                  empty lien or type, as the seeds write it); the issuer kind (company, fund_vehicle) for issuer_category
-- value_after      what the correction sets: production's value, or '(empty)' for a withdrawal of a lien or a type (production's set holds an
--                  empty value), null for a withdrawal of any other field; the issuer kind for issuer_category
-- value_typed      what was typed (white space made one space)
-- read_status      the roll-up's status of the field: value, undecided (production decides it from words in a fund's name), no_rule (the
--                  combination of category, lien, type and issuer kind is not allowed), null where the read has no category
-- class_basis      what the read's value rested on. default (fix round 1, ruling 34): the read did not state it and it came from the default
--                  issuer kind (company): the issuer kind itself, and a roll-up field whose deciding rule has the issuer kind as its only key.
--                  A correction reproduced on that basis is reproduced BY THE DEFAULT, not by a reading: the page states no issuer kind on these
--                  positions. Otherwise page | label_only | unsure_rule (as int_class_value_candidate: the read's category came from the label only, or from a
--                  page rule on the unsure list); for lien_position and instrument_type label_only where THAT field came from the label
--                  only (status label_only); for issuer_category label_only where the issuer kind came from the label
-- outcome / reason, the first that holds:
--   rejected  target_not_position   the target is not a position after corrections (int_row_corrected), as slice 5
--   no_op     target_not_published  the target is a position but not published (a JV or subsidiary schedule row): the class is read for
--                                   published positions only, so there is nothing to compare with or to set (6 on 2026-11-29). Not a fault of
--                                   the correction (fix round 1, ruling 35). Slice 5 applies numeric corrections to such rows (144 on converted
--                                   fields); the class step does not: a stated difference of treatment. Closing it needs a class read for
--                                   unpublished position rows.
--   failed    value_not_known       the value is not in production's set for the field (seed class_prod_value), or an issuer category with
--                                   no issuer kind (seed class_issuer_category), or a withdrawal of an issuer category
--   no_op     already_absent        a withdrawal of a field the read holds as empty or not at all (slice 5)
--   applied   rollup_undecided      the roll-up does not decide the field for this combination (undecided): the correction's value is set
--   applied   read_has_no_value     the read has no value (no category, a combination with no rule, or an empty lien or type) and the
--                                   correction gives one
--   no_op     reproduced_by_read    the roll-up equals the correction's value: this layer's read, rolled up, gives the value production's
--                                   correction gives. Consistency between this layer and a correction, not evidence that the correction is
--                                   right (production applies its own corrections, so its value already equals the correction: C0 section 7).
--                                   Nothing is retired: production still applies them.
--   applied   class_basis_label_only / class_basis_unsure_rule  the correction differs and the read's category rests on the label only / on
--                                   an unsure page rule
--   applied   (reason empty)        any other: the correction differs from the roll-up (a vocabulary line, a roll-up choice, a read of the
--                                   page that differs)
-- Conflict (PR 42 review fix 3, 2026-12-18; decided at the screen before): after the outcomes above, the corrections of one position and
-- field that are not rejected expected_value_differs and set different values (white space made one space) are all rejected conflict
-- (macro text_correction_conflict). A stale warehouse correction does not count, so it cannot reject a valid one.
-- The outcome 'applied' sets the corrected value in int_class_corrected; an applied issuer_category also sets the issuer kind of the position
-- in int_class_position (issuer_kind_from correction) and the roll-up is looked up again. A reproduced issuer correction also takes
-- effect there when the name-corrected read disagrees. Its outcome here continues to describe the printed-text comparison.
-- Agreement with the read is consistency, not correctness: the read and a typed correction can both be wrong, and no page was read by a person.
with target as (
    select
        s.correction_id
        , s.store
        , s.cik
        , s.accession
        , s.context_id
        , s.field
        , s.field_row
        , s.is_withdrawal
        , s.expected_value
        , nullif(trim(regexp_replace(s.value, '\s+', ' ', 'g')), '') as value_typed
        , {{ text_correction_conflict_key('class') }} as conflict_key
    from {{ ref('int_correction_screen') }} s
    where s.step = 'class' and s.screen_outcome is null
)

, vocab as (
    select
        t.*
        , case
            when t.is_withdrawal then e.value
            when t.field_row = 'issuer_kind' then ic.issuer_kind
            else v.value
          end as set_value
        , t.is_withdrawal and t.field_row <> 'issuer_kind' as withdrawal_valid
    from target t
    left join {{ ref('class_prod_value') }} v on v.field = t.field_row and v.value = t.value_typed and not t.is_withdrawal
    left join {{ ref('class_prod_value') }} e on e.field = t.field_row and e.value = '(empty)'
    left join {{ ref('class_issuer_category') }} ic on ic.issuer_category = t.value_typed and t.field_row = 'issuer_kind'
)

, joined as (
    select
        x.*
        , r.accession is not null as is_position_after
        , coalesce(r.is_published, false) as is_published
        , b.category as read_category
        , b.lien as read_lien
        , b.instrument_type as read_instrument_type
        , b.issuer_kind as read_issuer_kind
        , b.read_by
        , case
            when b.accession is null then 'none'
            -- fix round 1 (ruling 34): a field the read did not state and that came from the default issuer kind: the issuer kind itself
            -- and every roll-up field whose deciding rule has the issuer kind as its only key
            when x.field_row = 'issuer_kind' and b.issuer_kind_from = 'default' then 'default'
            when b.issuer_kind_from = 'default' and rr.rule_id is not null and rr.category = '*' and rr.lien = '*'
                 and rr.instrument_type = '*' and rr.issuer_kind <> '*' then 'default'
            when x.field_row = 'issuer_kind' and b.issuer_kind_from = 'label' then 'label_only'
            when x.field_row = 'issuer_kind' then 'page'
            when x.field_row = 'lien_position' and b.lien_status = 'label_only' then 'label_only'
            when x.field_row = 'instrument_type' and b.instrument_type_status = 'label_only' then 'label_only'
            when b.category_source = 'label' then 'label_only'
            when u.unsure_other is not null then 'unsure_rule'
            else 'page'
          end as class_basis
        , case x.field_row
            when 'asset_category' then b.prod_asset_category
            when 'lien_position' then b.prod_lien_position
            when 'instrument_type' then b.prod_instrument_type
            when 'asset_class' then b.prod_asset_class
            when 'exposure_type' then b.prod_exposure_type
            when 'index_classification' then b.prod_index_classification
            when 'issuer_kind' then b.issuer_kind_rollup
          end as read_value
        , case x.field_row
            when 'asset_category' then b.status_asset_category
            when 'lien_position' then b.status_lien_position
            when 'instrument_type' then b.status_instrument_type
            when 'asset_class' then b.status_asset_class
            when 'exposure_type' then b.status_exposure_type
            when 'index_classification' then b.status_index_classification
            when 'issuer_kind' then 'value'
          end as read_status
    from vocab x
    left join {{ ref('int_row_corrected') }} r on r.accession = x.accession and r.context_id = x.context_id
    left join {{ ref('int_class_read_basis') }} b on b.accession = x.accession and b.context_id = x.context_id
    left join {{ ref('int_class_text_rule') }} u on u.rule_id = b.category_rule_id and u.unsure_other is not null
    left join {{ ref('int_class_rollup') }} rr
        on rr.target_field = x.field_row
        and rr.rule_id = case x.field_row
            when 'asset_category' then b.rule_asset_category
            when 'lien_position' then b.rule_lien_position
            when 'instrument_type' then b.rule_instrument_type
            when 'asset_class' then b.rule_asset_class
            when 'exposure_type' then b.rule_exposure_type
            when 'index_classification' then b.rule_index_classification
          end
)

, decided as (
select
    correction_id
    , store
    , cik
    , accession
    , context_id
    , field
    , field_row
    , is_withdrawal
    , value_typed
    , expected_value
    , read_value as value_before
    , set_value as value_after
    , read_status
    , read_by
    , read_category
    , read_lien
    , read_instrument_type
    , read_issuer_kind
    , class_basis
    , case
        when not is_position_after then 'rejected|target_not_position'
        when not is_published then 'no_op|target_not_published'
        -- an undecided roll-up holds no value to replace: it is stated as '(undecided)', never as '(empty)' (which means the roll-up decides an empty value)
        when store = 'warehouse'
             and case when read_status = 'undecided' then '(undecided)' else coalesce(read_value, '(empty)') end is distinct from expected_value
            then 'rejected|expected_value_differs'
        when not (withdrawal_valid or set_value is not null) then 'failed|value_not_known'
        when is_withdrawal and coalesce(read_value, '(empty)') = '(empty)' and read_status is distinct from 'undecided'
            then 'no_op|already_absent'
        when read_status = 'undecided' then 'applied|rollup_undecided'
        when not is_withdrawal and set_value is not distinct from read_value then 'no_op|reproduced_by_read'
        when not is_withdrawal and coalesce(read_value, '(empty)') = '(empty)' then 'applied|read_has_no_value'
        when class_basis = 'label_only' then 'applied|class_basis_label_only'
        when class_basis = 'unsure_rule' then 'applied|class_basis_unsure_rule'
        else 'applied|'
      end as outcome_key
    , conflict_key
from joined
)

, conflicted as (
    {{ text_correction_conflict('decided', "(select accession, context_id from " ~ ref('int_row_corrected') ~ ")") }}
)

select * exclude (conflict_key) from conflicted
