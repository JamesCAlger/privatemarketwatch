-- Text slice L task L8 (2026-11-28): the corrected issuer and instrument text of every position after corrections, beside the value
-- the name read gave. The text analogue of int_field_corrected (a name is text, and int_field_corrected holds numbers and eleven fixed
-- fields, so a name has a model of its own; same rules: never erase, the value before stays beside the value after).
-- One row per (accession, context_id, field) with field issuer or instrument_text, for each position after corrections
-- (int_row_corrected) that has a read value (int_text_name_read) or an applied name correction. A position the read does not value and
-- no correction supplies has no row (the read has no value for it), except a published position with no printed row, which has a row
-- for both fields (final fix wave, below).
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
--                  no_page_row  (final fix wave) published after corrections, no printed row, no correction: value = value_read
-- reason           null       status read
--                  no_page_row_label_read | no_page_row_whole_label | no_page_row_no_value   status no_page_row (below)
--                  correction_applied | correction_applied_<class> | correction_withdrawn. The class is the reason of the applied outcome
--                  (int_correction_name; one per correction): instrument_withheld, page_rule_gives_no_instrument, label_text_over_page
--                  (the corrected text is the label's spelling over a different printed value). A reader of the published value sees
--                  the class here. The reason changes no value.
-- bracket_moved   (L11 A1) true where the published value is the read's and the read's cut moved a closing bracket from the tail back to
--                  the issuer ("A (B - Class A Units)" is issuer "A (B)"): the value is then not a verbatim slice of the printed cell or the
--                  label. False where a correction set or withdrew the value, and on every instrument row (review M1: the instrument of such a
--                  cut is a verbatim slice).
-- correction_id, correction_store, correction_note   the correction that set the value (two applied corrections of one name set one
--                  value, the screen rejects different ones: the one from row_corrections_by_context wins, then the lowest id) and
--                  its own reason text
-- page_value       the page's value where source_read is page; null otherwise (the read's value IS the page's where the page has one)
-- differs_from_page  true where a correction applied and the page has a value that differs from the corrected one (every such row is
--                  listed in the baseline); false where it applied and the page has none (page silent: the read was the label's or
--                  empty); null where no correction applied
-- Agreement with the page or with the read is consistency, not correctness; a correction typed by an agent can be wrong, and the page
-- decides where they differ only because the owner chose the page.
--
-- Final fix wave (2026-11-28, controller ruling 34): ONE published basis for names, the one after corrections (int_row_corrected
-- is_published, as cmp_name and the spine use). The read cannot see corrections (pytest test_text_models_no_production.py), so its
-- is_published is the page's (int_page_name_cell); this model, which sits after corrections, applies the corrected basis:
-- has_page_row     the position has a published printed row (a row of int_page_name_cell). False on a position that a correction made
--                  published and that has no printed row (60 on 2026-11-28: 10 and 50 positions of two funds; 0 since L11 part B, which
--                  finds the row of all 60 after corrections, see below).
-- status no_page_row  a position published after corrections with no printed row and no applied correction of this field: the value
--                  is the read's (the label's; the read grades every label value untested), or empty. Every such position has a row
--                  for BOTH fields, so an empty one is explicit, never a missing row. reason says which:
--                  no_page_row_label_read   the label was read by a rule (value = the label's part)
--                  no_page_row_whole_label  the label could not be read (int_label_outcome unparsed) and the value is the whole-label
--                                           fallback (owner 2026-11-26: an untested reading is preferred to a missing one). Counted in
--                                           the unparsed ceilings (key <reason>_no_page_row), a finding of its own
--                                           (int_name_corrected_finding) and an owner question.
--                  no_page_row_no_value     no value: the read has none for this field
--                  A correction applied on such a position keeps status corrected (has_page_row false says it has no printed row).
-- label_unparsed_reason  int_label_outcome.unparsed_reason where the label is unparsed, else null.
-- The macro name_corrected_status decides status and reason (unit test int_name_corrected_values: false positives c14, c15).
--
-- L11 part B (2026-11-29, controller ruling): the page read after corrections. A position a correction made published that the read has
-- no row for is placed on a printed row by int_name_corrected_page_cell (the facts of its own context, all in one row) and read there with
-- the same page rule and macro as int_page_name_cell. Where it is placed:
-- (The page_row_found_by column is the ruling's "column saying which placement made it".)
-- has_page_row     true (it was false before part B); page_row_found_by says which placement made it:
-- page_row_found_by  read               the position has a row of int_page_name_cell (placed by its fair-value fact, before corrections)
--                    after_corrections  placed by int_name_corrected_page_cell (placement_status one_row)
--                    null               no printed row (status no_page_row where no correction applied)
-- page_placement_basis  for after_corrections: fair_value or other_facts (int_name_corrected_page_cell.placement_basis)
-- status page_row_after_corrections  no applied correction, the row was found after corrections. value is the page's value (normalised as
--                  the read normalises a page value), graded untested (value_grade); where the page gives none, the read's (label) value,
--                  except an instrument the page rule withholds (no instrument column, ruling 19: never published). reason
--                  after_corrections_page | _label_read | _whole_label | _withheld | _no_value (macro name_corrected_read_reason).
--                  A typed correction still wins over the page value (status corrected), and the page value is kept beside it
--                  (page_value, differs_from_page), so a correction on such a position can be checked against the printed row.
-- page_value       the page's value: the value found after corrections where page_row_found_by is after_corrections, else the read's value
--                  where its source is page (as before)
-- page_rule_id, page_grade  the page rule that gave page_value and its grade (untested for a value found after corrections)
-- value_grade      the grade of the published value where no correction set it: the read's grade, or untested for a page value found after
--                  corrections; null where a correction set the value or nothing is published
-- label_value, label_rule_id  the label's value of the field as the read holds it (its value where the read's source is label, else the
--                  read's other value) and its rule. The label check of a row found after corrections is int_name_corrected_constraint
--                  (N4/N5 _corrected), not the read's.
with position as (
    select r.accession, r.context_id, r.cik, r.report_date, r.is_published
        , pc.accession is not null as on_read_page
        , coalesce(npc.placement_status = 'one_row', false) as found_after
        , pc.accession is not null or coalesce(npc.placement_status = 'one_row', false) as has_page_row
        , case when pc.accession is not null then 'read'
               when npc.placement_status = 'one_row' then 'after_corrections' end as page_row_found_by
        , case when npc.placement_status = 'one_row' then npc.placement_basis end as page_placement_basis
    from {{ ref('int_row_corrected') }} r
    left join {{ ref('int_page_name_cell') }} pc on pc.accession = r.accession and pc.context_id = r.context_id
    left join {{ ref('int_name_corrected_page_cell') }} npc on npc.accession = r.accession and npc.context_id = r.context_id
)

, after_page as (
    -- L11 part B: the page value of a position placed after corrections, normalised as the read normalises a page value (macro name_norm)
    select n.accession, n.context_id, f.field
        , nullif({{ name_norm("case f.field when 'issuer' then n.issuer_text else n.instrument_text end", name_mark_pattern()) }}, '') as page_value
        , n.rule_id as page_rule_id
        , f.field = 'instrument_text' and r.rule_id is not null and r.instrument_column is null as page_withholds
        , f.field = 'issuer' and coalesce(n.bracket_moved, false) as page_bracket_moved  -- review M1: the issuer only
    from {{ ref('int_name_corrected_page_cell') }} n
    cross join (values ('issuer'), ('instrument_text')) f(field)
    left join {{ ref('int_page_name_rule') }} r on r.rule_id = n.rule_id
    where n.placement_status = 'one_row'
)

, outcome as (
    select accession, context_id, outcome, unparsed_reason from {{ ref('int_label_outcome') }}
)

, read as (
    select accession, context_id, part as field, value, source, rule_id, grade, bracket_moved, other_value, other_rule_id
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
    union
    -- final fix wave: both fields of every position published after corrections that the read has no printed row for (an empty value
    -- is a row); L11 part B: whether or not its row was found after corrections
    select p.accession, p.context_id, f.field
    from position p
    cross join (values ('issuer'), ('instrument_text')) f(field)
    where p.is_published and not p.on_read_page
)

, decided as (
    select
        k.accession
        , k.context_id
        , k.field
        , p.cik
        , p.report_date
        , p.is_published
        , p.has_page_row
        , p.page_row_found_by
        , p.page_placement_basis
        , r.value as value_read
        , r.source as source_read
        , r.rule_id as rule_id_read
        , r.grade as grade_read
        , r.bracket_moved as bracket_moved_read
        , r.other_value as other_value_read
        , r.other_rule_id as other_rule_id_read
        , ap.page_value as page_value_after
        , ap.page_rule_id as page_rule_id_after
        , coalesce(ap.page_withholds, false) as page_withholds
        , ap.page_bracket_moved
        , case when lo.outcome = 'unparsed' then lo.unparsed_reason end as label_unparsed_reason
        , o.correction_id
        , o.is_withdrawal
        , o.value_after
        , o.reason as applied_reason
        , o.store as correction_store
        , {{ name_corrected_status('p.is_published', 'p.has_page_row', 'o.correction_id', 'o.is_withdrawal', 'p.page_row_found_by') }}
            as status
        , {{ name_corrected_read_reason('p.is_published', 'p.has_page_row', 'r.value', 'r.source', 'lo.outcome', 'p.page_row_found_by',
                                        'ap.page_value', 'coalesce(ap.page_withholds, false)') }} as read_reason
    from keys k
    join position p on p.accession = k.accession and p.context_id = k.context_id
    left join read r on r.accession = k.accession and r.context_id = k.context_id and r.field = k.field
    left join after_page ap on ap.accession = k.accession and ap.context_id = k.context_id and ap.field = k.field
    left join one o on o.accession = k.accession and o.context_id = k.context_id and o.field = k.field
    left join outcome lo on lo.accession = k.accession and lo.context_id = k.context_id
)

, valued as (
    select
        d.*
        -- the value before corrections: the page's where the row was found after corrections and the page gives one; nothing where the
        -- page withholds the label's instrument (ruling 19); else the read's
        , case
            when d.page_row_found_by = 'after_corrections' and d.page_value_after is not null then d.page_value_after
            when d.page_row_found_by = 'after_corrections' and d.page_withholds then null
            else d.value_read
          end as value_before
        , case
            when d.page_row_found_by = 'after_corrections' then d.page_value_after
            when d.source_read = 'page' then d.value_read
          end as page_value
    from decided d
)

select
    d.accession
    , d.context_id
    , d.field
    , d.cik
    , d.report_date
    , d.is_published
    , d.has_page_row
    , d.value_read
    , d.source_read
    , d.rule_id_read
    , d.grade_read
    , case
        when d.correction_id is not null then false
        when d.page_row_found_by = 'after_corrections' and d.page_value_after is not null then d.page_bracket_moved
        else coalesce(d.bracket_moved_read, false)
      end as bracket_moved
    , case
        when d.correction_id is null then d.value_before
        when d.is_withdrawal then null
        else d.value_after
      end as value
    , d.status
    , case
        when d.correction_id is null then d.read_reason
        when d.is_withdrawal then 'correction_withdrawn'
        when d.applied_reason is not null then 'correction_applied_' || d.applied_reason
        else 'correction_applied'
      end as reason
    , d.label_unparsed_reason
    , d.correction_id
    , d.correction_store
    , c.reason as correction_note
    , d.page_value
    , case
        when d.correction_id is null then null
        when d.page_value is not null then d.page_value is distinct from d.value_after
        else false
      end as differs_from_page
    , d.page_row_found_by
    , d.page_placement_basis
    , case
        when d.page_row_found_by = 'after_corrections' then d.page_rule_id_after
        when d.source_read = 'page' then d.rule_id_read
      end as page_rule_id
    , case
        when d.page_row_found_by = 'after_corrections' and d.page_value_after is not null then 'untested'
        when d.page_row_found_by = 'after_corrections' then null
        when d.source_read = 'page' then d.grade_read
      end as page_grade
    , case
        when d.correction_id is not null then null
        when d.page_row_found_by = 'after_corrections' and d.page_value_after is not null then 'untested'
        when d.page_row_found_by = 'after_corrections' and d.page_withholds then null
        else d.grade_read
      end as value_grade
    , case when d.source_read = 'label' then d.value_read else d.other_value_read end as label_value
    , case when d.source_read = 'label' then d.rule_id_read else d.other_rule_id_read end as label_rule_id
from valued d
left join {{ ref('stg_correction') }} c on c.correction_id = d.correction_id
