-- Text slice L task L8 (2026-11-28; fix round 1 the same day): the name corrections (issuer_name, instrument_description) as a TEST SET
-- for the name read, then decided. One row per correction target that passes int_correction_screen at step text (seed
-- correction_field), same grain as the screen (correction_id, accession, context_id). int_correction_application takes the outcome of
-- each row from here.
--
-- This model reads the name read (int_text_name_read), what the read withholds (int_text_name_withheld) and the page models that say
-- whether a position's page rule has an instrument column. Newly placed rows use the page read from int_name_corrected_page_cell
-- before any name correction. The read does NOT read this model,
-- int_correction_application or int_name_corrected: the corrected value is a step downstream of the read, as slice 5 does for amounts
-- and rates (pytest test_text_models_no_production.py).
--
-- A typed correction is NORMALISED before it is stored or compared (fix round 1): trailing footnote marks removed, white space made one
-- space, nothing else (macro name_norm, the way the read writes a name). value_after is that text, so it can differ from what was typed
-- (a trailing "(1)" is dropped; a run of spaces becomes one). A correction whose value is only a mark normalises to nothing: it is
-- rejected (value_is_only_a_mark), never applied with an empty value. The conflict key (macro text_correction_conflict_key) collapses
-- white space but does not strip marks, so "X" and "X (1)" set on one position and field are a conflict (conservative; none today).
-- Conflict (PR 42 review fix 3, 2026-12-18; decided at the screen before): after every outcome below, the corrections of one position
-- and field that are not rejected expected_value_differs and set different text are all rejected conflict (macro
-- text_correction_conflict). A stale warehouse correction does not count, so it cannot reject a valid one.
--
-- value_before     the same baseline int_name_corrected uses: the newly placed page value, null if that page withholds the
--                  instrument, else the original read value
-- value_after      the value the correction sets, normalised as above; null for a withdrawal
-- read_source      page | label (the source of value_before); null where the read has none
-- page_value       the page's value where read_source is page, else null; label_value the label's part: the read's other value where the
--                  page leads, the read value where the label is the source, else null
-- read_withheld    the instrument the read does not publish: the page rule of the position has no instrument column, its cell gives
--                  none and the label has one (int_text_name_withheld). Only for the instrument.
-- page_rule_no_instrument  the page rule that read the position has no instrument column and the cell gives no instrument
-- difference_kind  the correction against the read value, macro name_difference (both normalised by macro name_norm): agree, case_only,
--                  punctuation_only, label_longer, page_longer, different. Null where there is no read value or a withdrawal. Only
--                  agree is "reproduced by the read": a difference in case or punctuation is a difference, classified here, not excused.
-- outcome / reason:
--   rejected  value_is_only_a_mark   the value is not empty but is only footnote marks: nothing to store
--   no_op     already_absent         a withdrawal of a name the read does not hold
--   applied   (reason empty)         a withdrawal of a name the read holds
--   no_op     reproduced_by_read     the correction agrees with the read value (difference_kind agree). The correction changes nothing
--                                    here: the page-led read gives its value without it. Reproduced is consistency, not a reason to
--                                    retire the correction (final fix wave, F4): on 2026-11-28 only 49 of the 549 rest on a checked read
--                                    (page and label agree); 500 rest on untested page reads only. Production still applies them.
--   A correction the read does not reproduce is applied (a correction is an explicit instruction for that position); it carries ONE
--   reason, the first that holds in this order (owner ruling 30 and the owner decision on withheld instruments):
--   applied   instrument_withheld    the read withholds the instrument of this position (the label has one, the page rule has no
--                                    instrument column and the cell gives none) and the correction supplies one
--   applied   page_rule_gives_no_instrument  an instrument correction where the page rule has no instrument column and the cell gives
--                                    no instrument (page value empty): the instrument is real and no rule can read it. Wider than
--                                    instrument_withheld, which also needs a label instrument
--   applied   label_text_over_page   the correction agrees (strictly, macro name_difference agree) with the LABEL's part for that field
--                                    while the page prints another value (the page has a value, the correction is not it): the
--                                    published value takes the label's spelling over the printed one. Where the page is SILENT the
--                                    correction is not this class
--   applied   (reason empty)         any other: the correction differs from the read value, or the read has none
--   The corrected value of every applied row can differ from the page (int_name_corrected lists each one).
--   rejected  target_not_position    the target is not a position after corrections (int_row_corrected), decided FIRST, as
--                                    int_correction_application, int_correction_class and int_correction_industry decide it (owner
--                                    ruling 2026-12-21, account item 9: before it, 2 such targets read applied| here and rejected in
--                                    the application; now both models give them this label)
-- Several targets of one correction (a label text that names several contexts of the filing): each is decided on its own
-- context, as production sets every matching row (pipeline/unified_holdings.py lines 2399-2405 and 2452).
-- Agreement with the read or the label is consistency, not correctness: they and a typed correction can all be wrong, and no page was
-- read by a person.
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
        , nullif(trim(s.value), '') as value_typed
        , nullif({{ name_norm('s.value', name_mark_pattern()) }}, '') as value_norm
        , {{ text_correction_conflict_key('text') }} as conflict_key
    from {{ ref('int_correction_screen') }} s
    where s.step = 'text' and s.screen_outcome is null
)

, read as (
    select accession, context_id, part, value, source, other_value
    from {{ ref('int_text_name_read') }}
    where part in ('issuer', 'instrument_text') and level is null
)

, page_rule as (
    select
        c.accession
        , c.context_id
        , r.rule_id is not null and r.instrument_column is null and c.instrument_text is null as no_instrument
    from {{ ref('int_page_name_cell') }} c
    left join {{ ref('int_page_name_rule') }} r on r.rule_id = c.rule_id
)

, after_page as (
    {{ name_after_page() }}
)

, joined as (
    select
        t.*
        , {{ name_value_before('r.value', 'ap.page_value', 'ap.page_withholds') }} as read_value
        , case when ap.page_value is not null then 'page'
               when ap.page_withholds then null else r.source end as read_source
        , coalesce(ap.page_value, case when r.source = 'page' then r.value end) as page_value
        , case r.source when 'page' then r.other_value when 'label' then r.value end as label_value
        , w.accession is not null or coalesce(ap.page_withholds and ap.page_value is null and r.value is not null, false)
            as read_withheld
        , coalesce(ap.page_withholds and ap.page_value is null, p.no_instrument, false)
            and t.field_row = 'instrument_text' as page_rule_no_instrument
    from target t
    left join read r on r.accession = t.accession and r.context_id = t.context_id and r.part = t.field_row
    left join {{ ref('int_text_name_withheld') }} w
        on w.accession = t.accession and w.context_id = t.context_id and t.field_row = 'instrument_text'
    left join page_rule p on p.accession = t.accession and p.context_id = t.context_id
    left join after_page ap on ap.accession = t.accession and ap.context_id = t.context_id and ap.field = t.field_row
)

, position_after as (
    select distinct accession, context_id from {{ ref('int_row_corrected') }}
)

, compared as (
    select
        j.*
        , case when j.read_value is not null and j.value_norm is not null and not j.is_withdrawal
               then {{ name_difference('j.read_value', 'j.value_norm') }} end as difference_kind
        , j.label_value is not null and j.value_norm is not null and not j.is_withdrawal
          and {{ name_difference('j.label_value', 'j.value_norm') }} = 'agree' as agrees_with_label
        , pa.accession is not null as is_position_after
    from joined j
    left join position_after pa on pa.accession = j.accession and pa.context_id = j.context_id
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
    , read_value as value_before
    , case when is_withdrawal then null else value_norm end as value_after
    , value_typed
    , expected_value
    , read_source
    , page_value
    , label_value
    , read_withheld
    , page_rule_no_instrument
    , difference_kind
    , case
        when not is_position_after then 'rejected|target_not_position'
        -- a null read_value (nothing read, or an instrument the page rule withholds) is the warehouse's value: no text. There is no undecided state to tell apart.
        when store = 'warehouse' and coalesce(read_value, '(empty)') is distinct from expected_value
            then 'rejected|expected_value_differs'
        when not is_withdrawal and value_norm is null then 'rejected|value_is_only_a_mark'
        when is_withdrawal and read_value is null then 'no_op|already_absent'
        when is_withdrawal then 'applied|'
        when difference_kind = 'agree' then 'no_op|reproduced_by_read'
        when read_value is null and read_withheld then 'applied|instrument_withheld'
        when page_rule_no_instrument and page_value is null then 'applied|page_rule_gives_no_instrument'
        when page_value is not null and agrees_with_label then 'applied|label_text_over_page'
        else 'applied|'
      end as outcome_key
    , conflict_key
from compared
)

, conflicted as (
    {{ text_correction_conflict('decided', "(select accession, context_id from " ~ ref('int_row_corrected') ~ ")") }}
)

select * exclude (conflict_key) from conflicted
