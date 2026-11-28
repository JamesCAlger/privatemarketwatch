-- Text slice L task L8 (2026-11-28): the corrected issuer and instrument text of every position after corrections, beside the value
-- the name read gave. The text analogue of int_field_corrected (a name is text, and int_field_corrected holds numbers and eleven fixed
-- fields, so a name has a model of its own; same rules: never erase, the value before stays beside the value after).
-- One row per (accession, context_id, field) with field issuer or instrument_text, for each position after corrections
-- (int_row_corrected) that has a read value (int_text_name_read) or an applied name correction. A position the read does not value and
-- no correction supplies has no row (the read has no value for it).
--
-- This model is DOWNSTREAM of the read: it reads int_text_name_read and int_correction_application. The read reads neither it nor the
-- correction models (pytest test_text_models_no_production.py).
--
-- value_read, source_read, rule_id_read, grade_read   the read's row (page-led value, source page | label, rule, grade); null where
--                  the read has none
-- value            the value after corrections: the corrected text where a correction applied, null for a withdrawal, else value_read
-- status           read       no correction applied: value = value_read
--                  corrected  a correction applied (int_correction_application outcome applied at step text); value is its text
--                  withdrawn  a correction withdrew the name: value null
-- reason           null       status read
--                  correction_applied | correction_applied_<class> | correction_withdrawn. The class is the reason of the applied outcome
--                  (int_correction_name; one per correction): instrument_withheld, page_rule_gives_no_instrument, label_text_over_page
--                  (the corrected text is the label's spelling over a different printed value). A reader of the published value sees
--                  the class here. The reason changes no value.
-- correction_id, correction_store, correction_note   the correction that set the value (two applied corrections of one name set one
--                  value, the screen rejects different ones: the one from row_corrections_by_context wins, then the lowest id) and
--                  its own reason text
-- page_value       the page's value where source_read is page; null otherwise (the read's value IS the page's where the page has one)
-- differs_from_page  true where a correction applied and the page has a value that differs from the corrected one (every such row is
--                  listed in the baseline); false where it applied and the page has none (page silent: the read was the label's or
--                  empty); null where no correction applied
-- Agreement with the page or with the read is consistency, not correctness; a correction typed by an agent can be wrong, and the page
-- decides where they differ only because the owner chose the page.
with position as (
    select accession, context_id, cik, report_date, is_published from {{ ref('int_row_corrected') }}
)

, read as (
    select accession, context_id, part as field, value, source, rule_id, grade
    from {{ ref('int_text_name_read') }}
    where part in ('issuer', 'instrument_text') and level is null
)

, applied as (
    select
        a.accession
        , a.context_id
        , a.field_row as field
        , a.correction_id
        , a.store
        , a.reason
        , a.is_withdrawal
        , a.value_after
        , row_number() over (
            partition by a.accession, a.context_id, a.field_row
            order by case a.store when 'row_corrections_by_context' then 0 else 1 end, a.correction_id
          ) as pick
    from {{ ref('int_correction_application') }} a
    where a.outcome = 'applied' and a.step = 'text'
)

, one as (
    select * from applied where pick = 1
)

, keys as (
    select accession, context_id, field from read
    union
    select accession, context_id, field from one
)

select
    k.accession
    , k.context_id
    , k.field
    , p.cik
    , p.report_date
    , p.is_published
    , r.value as value_read
    , r.source as source_read
    , r.rule_id as rule_id_read
    , r.grade as grade_read
    , case
        when o.correction_id is null then r.value
        when o.is_withdrawal then null
        else o.value_after
      end as value
    , case
        when o.correction_id is null then 'read'
        when o.is_withdrawal then 'withdrawn'
        else 'corrected'
      end as status
    , case
        when o.correction_id is null then null
        when o.is_withdrawal then 'correction_withdrawn'
        when o.reason is not null then 'correction_applied_' || o.reason
        else 'correction_applied'
      end as reason
    , o.correction_id
    , o.store as correction_store
    , c.reason as correction_note
    , case when r.source = 'page' then r.value end as page_value
    , case
        when o.correction_id is null then null
        when r.source = 'page' then r.value is distinct from o.value_after
        else false
      end as differs_from_page
from keys k
join position p on p.accession = k.accession and p.context_id = k.context_id
left join read r on r.accession = k.accession and r.context_id = k.context_id and r.field = k.field
left join one o on o.accession = k.accession and o.context_id = k.context_id and o.field = k.field
left join {{ ref('stg_correction') }} c on c.correction_id = o.correction_id
