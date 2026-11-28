-- Text slice L task L8 (2026-11-28): the name corrections (issuer_name, instrument_description) as a TEST SET for the name read,
-- then decided. One row per correction target that passes int_correction_screen at step text (seed correction_field), same grain
-- as the screen (correction_id, accession, context_id). int_correction_application takes the outcome of each row from here.
--
-- This model reads the name read (int_text_name_read) and what the read withholds (int_text_name_withheld). The read does NOT read this
-- model, int_correction_application or int_name_corrected: the corrected value is a step downstream of the read, as slice 5 does for
-- amounts and rates (pytest test_text_models_no_production.py).
--
-- value_before     the READ value of the name part on the context (the page-led value, normalised), null where the read has none
-- value_after      the value the correction sets, written the way the read writes a name (macro name_norm: trailing footnote marks
--                  removed, white space made one space, nothing else); null for a withdrawal
-- read_source      page | label (the source of value_before); null where the read has none
-- read_withheld    the instrument the read does not publish: the page rule of the position has no instrument column and its cell gives
--                  none (int_text_name_withheld). Only for the instrument.
-- difference_kind  the correction against the read value, macro name_difference (both normalised by macro name_norm: trailing footnote
--                  marks removed, white space made one space): agree, case_only, punctuation_only, label_longer, page_longer,
--                  different. Null where there is no read value or a withdrawal. Only agree is "reproduced by the read": a difference
--                  in case or punctuation is a difference, classified here, not excused.
-- outcome / reason:
--   no_op     already_absent         a withdrawal of a name the read does not hold
--   applied   (reason empty)         a withdrawal of a name the read holds
--   no_op     reproduced_by_read     the correction agrees with the read value (difference_kind agree). The correction changes nothing
--                                    and is retirable: the page-led read gives its value without it
--   applied   instrument_withheld    the read withholds the instrument of this position (no page instrument column, no text after a
--                                    separator in the cell) and the correction supplies one. A correction is an explicit instruction
--                                    for that position, so it is applied; the distinct reason lets these be counted and listed
--   applied   (reason empty)         otherwise: the correction differs from the read value, or the read has none. The published
--                                    corrected value then differs from the page (int_name_corrected lists each such row)
-- Several targets of one correction (a label text that names several contexts of the filing): each is decided on its own
-- context, as production sets every matching row (pipeline/unified_holdings.py lines 2399-2405 and 2452).
-- Agreement with the read is consistency, not correctness: the read and a typed correction can both be wrong, and no page was read by a
-- person.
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
        , nullif({{ name_norm('s.value', name_mark_pattern()) }}, '') as value_norm
    from {{ ref('int_correction_screen') }} s
    where s.step = 'text' and s.screen_outcome is null
)

, read as (
    select accession, context_id, part, value, source
    from {{ ref('int_text_name_read') }}
    where part in ('issuer', 'instrument_text') and level is null
)

, joined as (
    select
        t.*
        , r.value as read_value
        , r.source as read_source
        , w.accession is not null as read_withheld
    from target t
    left join read r on r.accession = t.accession and r.context_id = t.context_id and r.part = t.field_row
    left join {{ ref('int_text_name_withheld') }} w
        on w.accession = t.accession and w.context_id = t.context_id and t.field_row = 'instrument_text'
)

, compared as (
    select
        *
        , case when read_value is not null and value_norm is not null and not is_withdrawal
               then {{ name_difference('read_value', 'value_norm') }} end as difference_kind
    from joined
)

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
    , read_source
    , read_withheld
    , difference_kind
    , case
        when is_withdrawal and read_value is null then 'no_op|already_absent'
        when is_withdrawal then 'applied|'
        when difference_kind = 'agree' then 'no_op|reproduced_by_read'
        when read_value is null and read_withheld then 'applied|instrument_withheld'
        else 'applied|'
      end as outcome_key
from compared
