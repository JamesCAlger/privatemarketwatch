-- Text slice C task C4 (2026-11-29): per fund, quarter and field (category, lien, instrument_type, issuer_kind), how the published
-- positions of the read side stand. Reported, not gated (no pass mark; every disagreement is a held row and a finding).
--   positions                 published positions (one row each per field)
--   agree, refined, differ    heading and cell both state the field: equal / parent and child (category only) / outside one family
--   one_source, no_value      one page source states it (the role's cash counts here, source_role) / none
--   label_only                no page source states it; the label's value is published (fix round 1, ruling 16, with the guard)
--   coverage                  compared / positions (percent): how much of the fund the agreement share speaks for (review M2)
--   not_compared              lien only: the published category takes no lien, or there is no category
--   compared                  agree + refined + differ
--   share_agree               100 * (agree + refined) / compared. refined is agreement at the parent level only: the child rests on one source
--   share_agree_exact         100 * agree / compared
--   label_agree, label_refines, label_agrees_with_other_source, label_differ, label_compared  the label check: where the label states a
--                             value for a field the page
--                             publishes (refines: parent or child, not a difference)
--   grade_checked, grade_untested
-- Agreement is consistency between texts the same filer typed (heading, cell and label), not correctness. No page was read by a person.
with base as (
    select cik, report_date, field
        , count(*) as positions
        , count(*) filter (where status = 'agree') as agree
        , count(*) filter (where status = 'refined') as refined
        , count(*) filter (where status = 'differ') as differ
        , count(*) filter (where status = 'one_source') as one_source
        , count(*) filter (where status = 'label_only') as label_only
        , count(*) filter (where status = 'no_value') as no_value
        , count(*) filter (where status = 'not_compared') as not_compared
        , count(*) filter (where source = 'heading') as source_heading
        , count(*) filter (where source = 'cell') as source_cell
        , count(*) filter (where source = 'role') as source_role
        , count(*) filter (where source = 'label') as source_label
        , count(*) filter (where label_check = 'agree') as label_agree
        , count(*) filter (where label_check = 'refines') as label_refines
        , count(*) filter (where label_check = 'agrees_with_other_source') as label_agrees_with_other_source
        , count(*) filter (where label_check = 'differ') as label_differ
        , count(*) filter (where grade = 'checked') as grade_checked
        , count(*) filter (where grade = 'untested') as grade_untested
    from {{ ref('int_text_class_read') }}
    where is_published
    group by 1, 2, 3
)

select *
    , agree + refined + differ as compared
    , case when agree + refined + differ > 0 then round(100.0 * (agree + refined) / (agree + refined + differ), 2) end as share_agree
    , case when agree + refined + differ > 0 then round(100.0 * agree / (agree + refined + differ), 2) end as share_agree_exact
    , label_agree + label_refines + label_agrees_with_other_source + label_differ as label_compared
    , round(100.0 * (agree + refined + differ) / positions, 2) as coverage
from base
