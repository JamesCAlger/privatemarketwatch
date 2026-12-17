-- Decides, for each correction target (int_correction_target), every outcome that needs no normalised value: whether
-- the correction is an evidence note, a procedure, a field this layer does not hold, a refused key, a value that is not
-- of its field's type, a conflict, or a printed fair value that is not a dash or a zero (slice 5 Task 3). One row per
-- target, same grain. screen_outcome and screen_reason are null on a target that goes on to the value stage
-- (int_correction_application), which needs the position set after corrections (int_row_corrected) and the values.
-- Split from int_correction_application because int_row_corrected decides which contexts corrections make positions
-- from the targets that pass this screen, and the application needs that set.
--
-- What each correction sets (field_row, value_column): the field row of int_field_corrected and the column on it.
--   step filed / converted     field_row = layer_field, value_column 'value'
--   interest_rate_kind         field_row interest_rate, value_column 'rate_kind' (a column of that row)
--   step label                 (text slice L task L1: a relabel) field_row 'label', value_column 'value'; the value is
--                              text, so it is not tested as a number; two relabels with different text conflict
--   step text                  (text slice L task L8: a name correction, issuer_name or instrument_description) field_row
--                              issuer or instrument_text, value_column 'value'; the value is text, so it is not tested as a
--                              number; two corrections of one name with different text (white space made one space)
--                              conflict. A name field is no longer deferred.
--   step class                 (text slice C task C10: the seven class fields) field_row = layer_field (production's field name, or
--                              issuer_kind for issuer_category), value_column 'value'; the value is text, so it is not tested as a
--                              number; two corrections of one field with different text conflict. A class field is no longer deferred.
--   step industry              (text slice I task I6: extracted_industry) field_row industry, value_column 'value'; the value is text,
--                              so it is not tested as a number; two corrections of one position with different page keys (macro
--                              page_heading_key: case, '(continued)', marks and spacing are not differences) conflict. The
--                              industry field is no longer deferred.
--   step companion            field_row = companion_of (the main field), value_column = layer_field ('currency' or
--                              'fx_rate'); a companion with no column here (principal_fx_status) has none
-- is_withdrawal: kind value or add_row with an empty value (the store withdraws the field).
--
-- Screen, the first that fires:
--   no_op     evidence_only            kind evidence (sets nothing)
--   no_op     procedure_not_built      kind exception (a whole-coupon exemption; its procedure is not built,
--                                      slice 5 decision 5)
--   rejected  target_not_found         no target (key not_found, or a context the filed layer lacks)
--   rejected  expected_value_differs   a relabel whose expected label is not the context's identifier label
--   rejected  expected_value_differs   (slice 7) a warehouse correction at step filed, converted, reading_input or companion whose
--                                      expected_value is not the normalised value before it (int_correction_value_before)
--   deferred  field_not_held           step deferred (coupon and reference-rate text, maturity precision, the agent position metadata; names, classes and industry are held)
--   deferred  no_companion_column      a companion this layer has no column for
--   (slice 5 Task 4: rate corrections go on to the value stage; Task 3 held them as deferred rate_reading_not_rerun)
--   failed    value_not_numeric        an amount, rate or FX rate whose value is not a number
--   failed    value_not_date           a maturity date whose value is not an ISO date (YYYY-MM-DD)
--   failed    value_not_known          a rate kind other than all_in or cash (production's two explicit kinds)
--   failed    unit_not_known           a currency (value_unit, or a currency companion's value) that is not USD and not
--                                      a currency of stg_fx_rate
--   rejected  printed_cell_not_found   a fair value at step filed on a context with no fair-value fact whose printed
--                                      fair-value cell cannot be found (int_correction_fair_value_cell)
--   rejected  printed_cell_not_dash_or_zero  the same, where the printed cell is not a dash or a zero (owner answer of
--                                      2026-11-24 on decision 4)
--   rejected  conflict                 two corrections that pass the above set the same column of the same field row
--                                      of one target to different values (a withdrawal differs from any value);
--                                      neither applies (decision 7)
--   rejected  b2_rate_replacement_incomplete  another field of the same B2 cash-replacement leaf failed this
--                                      screen. The cash kind must not reinterpret an unreplaced filed rate.
with target as (
    select
        t.*
        , c.value
        , c.value_unit
        , c.expected_value
        , c.source_file
        , nullif(m.companion_of, '') as companion_of
    from {{ ref('int_correction_target') }} t
    join {{ ref('stg_correction') }} c on c.correction_id = t.correction_id
    left join {{ ref('correction_field') }} m
        on m.correction_field = t.field and regexp_full_match(t.store, m.store_pattern)
)

, known_currency as (
    select 'USD' as currency
    union
    select distinct currency from {{ ref('stg_fx_rate') }}
)

, described as (
    select
        t.*
        , case
            when t.step = 'companion' then t.companion_of
            when t.layer_field = 'rate_kind' then 'interest_rate'
            else t.layer_field
          end as field_row
        , case
            when t.step = 'companion' then t.layer_field
            when t.layer_field = 'rate_kind' then 'rate_kind'
            when t.step in ('filed', 'converted', 'reading_input', 'label', 'text', 'class', 'industry') then 'value'
          end as value_column
        , t.kind in ('value', 'add_row') and coalesce(trim(t.value), '') = '' as is_withdrawal
        , try_cast(trim(t.value) as double) as value_number
        , upper(trim(t.value)) as value_text
        -- slice 5 Task 4: a maturity date's value as a date (production's store writes YYYY-MM-DD)
        , case when regexp_full_match(trim(t.value), '[0-9]{4}-[0-9]{2}-[0-9]{2}') then try_cast(trim(t.value) as date) end
            as value_date
        , cf.identifier_label
        , cf.fair_value_fact_count
    from target t
    left join {{ ref('int_context_feature') }} cf on cf.accession = t.accession and cf.context_id = t.context_id
)

, first_screen as (
    select
        d.*
        , case
            when d.kind = 'evidence' then 'no_op|evidence_only'
            when d.kind = 'exception' then 'no_op|procedure_not_built'
            when d.context_id is null or d.target_role is null then 'rejected|target_not_found'
            when d.kind = 'relabel' and d.expected_value is distinct from d.identifier_label
                then 'rejected|expected_value_differs'
            -- slice 7: a new (warehouse) correction states the value it replaces and is rejected when the normalised read differs
            -- (the same number written differently passes); '(empty)' states that nothing is read. Copied corrections are not checked.
            when d.store = 'warehouse' and d.step in ('filed', 'converted', 'reading_input', 'companion')
                 and d.value_column is not null
                 and vb.value_before is distinct from d.expected_value
                 and not coalesce(abs(try_cast(vb.value_before as double) - try_cast(d.expected_value as double))
                     <= 1e-9 * greatest(1, abs(try_cast(d.expected_value as double))), false)
                then 'rejected|expected_value_differs'
            when d.step = 'deferred' then 'deferred|field_not_held'
            when d.step = 'companion' and d.value_column is null then 'deferred|no_companion_column'
            when d.field_row = 'maturity_date' and d.value_column = 'value' and not d.is_withdrawal
                 and d.value_date is null then 'failed|value_not_date'
            when d.value_column = 'rate_kind' and not d.is_withdrawal and lower(trim(d.value)) not in ('all_in', 'cash')
                then 'failed|value_not_known'
            when d.value_column in ('value', 'fx_rate') and d.field_row <> 'maturity_date' and d.step not in ('label', 'text', 'class', 'industry') and not d.is_withdrawal
                 and d.value_number is null then 'failed|value_not_numeric'
            when d.value_column = 'currency' and not d.is_withdrawal
                 and d.value_text not in (select currency from known_currency) then 'failed|unit_not_known'
            when d.value_unit is not null and upper(trim(d.value_unit)) not in (select currency from known_currency)
                then 'failed|unit_not_known'
            when d.step = 'filed' and d.field_row = 'fair_value' and d.fair_value_fact_count = 0
                 and (fc.printed_cell is null) then 'rejected|printed_cell_not_found'
            when d.step = 'filed' and d.field_row = 'fair_value' and d.fair_value_fact_count = 0
                 and not fc.prints_dash_or_zero then 'rejected|printed_cell_not_dash_or_zero'
          end as first_key
        , fc.printed_cell
    from described d
    left join {{ ref('int_correction_fair_value_cell') }} fc
        on fc.accession = d.accession and fc.context_id = d.context_id
    left join {{ ref('int_correction_value_before') }} vb
        on vb.correction_id = d.correction_id and vb.accession = d.accession and vb.context_id = d.context_id
)

, surviving as (
    -- the value each surviving correction sets, as one comparable text (a number as a double, a currency upper case)
    select
        *
        , case
            when is_withdrawal then '<withdrawn>'
            when value_column = 'currency' then value_text
            when value_column = 'rate_kind' then lower(trim(value))
            when step = 'label' then value
            -- text slice L task L8: a name is compared as text with white space made one space (the mark removal and the
            -- comparison with the read are int_correction_name's)
            -- (white space only: footnote marks are NOT stripped here, so "X" and "X (1)" set on one position and field are a
            -- conflict and neither is decided; conservative, none in the data. int_correction_name strips marks before it compares.)
            when step = 'text' then trim(regexp_replace(value, '\s+', ' ', 'g'))
            -- text slice C task C10: a class value is text too, white space made one space (the vocabulary check and the
            -- comparison with the roll-up are int_correction_class's)
            when step = 'class' then trim(regexp_replace(value, '\s+', ' ', 'g'))
            -- text slice I task I6: an industry is compared by its page key, as int_correction_industry compares it with the read
            when step = 'industry' then {{ page_heading_key('value') }}
            when field_row = 'maturity_date' then cast(value_date as varchar)
            else cast(value_number as varchar)
          end as value_key
    from first_screen
    where first_key is null
)

, conflict as (
    select accession, context_id, field_row, value_column
    from surviving
    group by 1, 2, 3, 4
    having count(distinct value_key) > 1
)

, conflicted as (
    select
        f.*
        , case when f.first_key is null and x.accession is not null then 'rejected|conflict' end as conflict_key
    from first_screen f
    left join conflict x
        on x.accession = f.accession and x.context_id = f.context_id and x.field_row = f.field_row
        and x.value_column = f.value_column
)

, incomplete_b2_replacement as (
    -- One B2 loader leaf per source file. Only leaves expanding into a cash replacement are grouped.
    select cik, source_file
    from conflicted
    where store = 'agent_b2_corrections' and nullif(source_file, '') is not null
    group by cik, source_file
    having count(*) filter (where field = 'interest_rate') > 0
       and count(*) filter (where field = 'interest_rate_kind') > 0
       and count(*) filter (where coalesce(first_key, conflict_key) is not null) > 0
)

, screened as (
    select c.*
        , coalesce(c.first_key, c.conflict_key,
            case when b.source_file is not null then 'rejected|b2_rate_replacement_incomplete' end) as outcome_key
    from conflicted c
    left join incomplete_b2_replacement b
        on c.store = 'agent_b2_corrections' and b.cik = c.cik and b.source_file = c.source_file
)

select
    correction_id
    , store
    , kind
    , cik
    , accession
    , context_id
    , field
    , layer_field
    , step
    , key_resolution
    , target_count
    , target_role
    , report_date
    , field_row
    , value_column
    , value
    , value_unit
    , expected_value
    , is_withdrawal
    , value_number
    , value_text
    , value_date
    , printed_cell
    , identifier_label
    , split_part(outcome_key, '|', 1) as screen_outcome
    , split_part(outcome_key, '|', 2) as screen_reason
from screened
