-- Text slice L task L9 (2026-11-28; fix round 1 the same day): this layer's issuer and instrument text against production's, on the
-- published basis, with one cause for every difference. One row per (accession, context_id, field) for field issuer and instrument_text.
--
-- Basis. Rows: cmp_row_set side = 'both' on the published basis (positions published in the warehouse that production also has), quarters in
-- cmp_excluded_quarter left out; joined on accession and context id (production's row on cmp_row_set.production_context_id, as cmp_rate
-- does). The positions published in the warehouse and not here are of three kinds: published on one side only (cmp_row_set side new_only),
-- in a quarter production has no rows for (cmp_excluded_quarter), and other (0 today). Counts per fund: scripts/text/q_l9_basis.sql and
-- baseline section 9 (over the five funds, 2026-11-28: 63,785 positions published in the warehouse, 60,737 in the
-- comparison, 33 published on one side only, 3,015 in excluded quarters, 0 other). 63,785 is the one published basis for names (after
-- corrections, final fix wave): 63,725 positions with a printed row plus 60 a correction made published with none. Production is the comparison side only: nothing here changes a value of the text read. This model sits
-- OUTSIDE the text read (it reads production through stg_holdings); no model of the read may depend on it
-- (tests: pytests/test_text_models_no_production.py).
-- Field pairs (this layer, int_name_corrected.value -> production, stg_holdings):
--   issuer           -> issuer_name
--   instrument_text  -> instrument_description
-- Both values are trimmed and an empty text is empty (null). Nothing else is done for `equal`: equal means the same characters.
-- result  equal | differ | empty_here (production has a value, this layer none) | empty_in_production | both_empty
--
-- cause is set on a `differ` and on an `empty_here` row by TESTS on features of the row, never by a list of ids. Closed list, applied in
-- this order, the first test that holds gives the cause. The column tests_matched names every test that holds, so an overlap is visible
-- and is counted in the baseline. "Loose form" is macro name_loose (case, punctuation, white space ignored, "&" read as "and"); it
-- exists ONLY in this comparison and changes no stored value. "Decorations" are the label's row number, marker and affiliation text
-- (int_label), which this layer's label step takes off and production keeps in a name. "Floor" is var cmp_name_min_chars: a text shorter
-- than that (in the loose form) cannot explain a difference.
--   convention                  the two texts are equal in the loose form.
--   warehouse_from_correction   this layer's value comes from an applied name correction (int_name_corrected.status corrected) and
--                               production's value is another. Evidence kept: production_equals_page, correction_id.
--   production_corrected        production's corrected_fields names this field and production's value differs from the value the read
--                               gave (value_read) and from this layer's: production applied a correction of its own.
--   production_keeps_row_number_or_marker  production's text is this layer's text followed by a rest that, in the loose form, is the
--                               label's row number, marker or affiliation text, or two of them (one occurrence each, nothing else).
--   production_keeps_heading_text  production's text is the industry or brand heading text of the label (int_label_part heading_text),
--                               or both, followed by this layer's text: production does not cut the heading.
--   production_instrument_keeps_rate_text  instrument only: production's instrument is this layer's instrument, or the label's
--                               instrument part, followed by the label's rate text and / or maturity text (parts rate_text,
--                               maturity_text), in the loose form.
--   production_keeps_label      production's text equals the label's part of this field (loose form, optionally followed by
--                               decorations) while the printed page gives a text that is not equal to the label's part (loose form).
--                               The label part must reach the floor.
--   production_instrument_keeps_label_tail  instrument only, for a label that declares no rate_text or maturity_text part: production's
--                               instrument is this layer's instrument followed by a remainder of at least the floor that is exactly
--                               what follows this layer's instrument at the END of the label (int_label_read.core): the loose form of
--                               the core ends with the loose form of this layer's instrument followed by the remainder.
--   old_wrong                   production's cut is wrong, each row listed (owner question 4), only where this layer's page cut was made
--                               (the page cell has no cut_refusal). Three patterns:
--                               issuer: the page cell has a separator, this layer's issuer is the printed text and production's issuer
--                               is a strict prefix of it, the next non-blank character after the prefix being a punctuation
--                               character (production cut inside the printed name);
--                               instrument (cut early): the same position's issuer pair has that shape and production's instrument is
--                               the cut-off rest of the issuer followed by this layer's instrument (decorations allowed);
--                               instrument (affiliation): production's instrument begins with the label's affiliation text followed
--                               by this layer's instrument (decorations allowed).
--   production_cuts_where_page_rule_refuses  the two cut patterns above hold but the page rule REFUSED to cut this cell
--                               (int_page_name_cell.cut_refusal is not null). Neither side is shown wrong (ruling 31): an owner
--                               question on the page rule. Every row is listed with the cell, the refusal, the held tail and
--                               production's two values (scripts/text/q_l9_refusal_list.sql).
--   production_instrument_is_withheld_label  empty_here only: this layer holds no instrument (the page rule has no instrument column and
--                               the cell gives none, owner Q8) and production's instrument equals the label's instrument that
--                               int_text_name_withheld holds beside the field (decorations allowed).
--   warehouse_whole_label_no_page_row  (final fix wave, controller ruling 34; it was malformed_label, a wrong name: the labels are well
--                               formed and the head cut had no printed headings to cut at) the position has no printed row and this
--                               layer's issuer is the whole label (int_name_corrected reason no_page_row_whole_label on the position's
--                               issuer row), on the issuer row or the instrument row of that position. Production's value is not
--                               tested: the fault named is this layer's (a whole label published as the issuer), whatever production
--                               holds. A whole-label value on a position WITH a printed row, or an empty value, is not this cause.
--   not_yet_explained           anything else. Ceiling per fund, field and cause (dbt_project.yml var cmp_name_max), every row listed
--                               in the baseline.
-- Null cause on equal, empty_in_production and both_empty rows. empty_in_production for an instrument is expected where the fund has no
-- instrument column and production fills the field only from the label (the owner decided those instruments are withheld).
-- Agreement with production is consistency, not correctness: a name both pipelines cut wrongly in the same way is `equal` here, and
-- `old_wrong` is a pattern decided by the printed cell, which the owner chose to lead; no page was read by a person.
{% set mark = name_mark_pattern() %}
{% set floor = var('cmp_name_min_chars') %}
with base as (
    select c.accession, c.context_id, coalesce(c.production_context_id, c.context_id) as production_context_id, c.cik, c.report_date
    from {{ ref('cmp_row_set') }} c
    where c.side = 'both'
      and c.basis = 'published'
      and not exists (
          select 1 from {{ ref('cmp_excluded_quarter') }} x where x.cik = c.cik and x.report_date = c.report_date
      )
)

, prod as (
    select
        accession_number as accession
        , src_context_id as context_id
        , nullif(trim(issuer_name), '') as issuer
        , nullif(trim(instrument_description), '') as instrument_text
        , corrected_fields
    from {{ ref('stg_holdings') }}
    where src_context_id is not null
)

, label_part as (
    -- one text per (position, part, level): where a part repeats (not today; tests/cmp_name_label_part_once.sql counts it) the first by
    -- position in the label is taken, so the choice is the same on every build
    select
        p.accession
        , p.context_id
        , arg_min(nullif({{ name_norm('p.text', mark) }}, ''), p.part_start) filter (where p.part = 'issuer') as label_issuer
        , arg_min(nullif({{ name_norm('p.text', mark) }}, ''), p.part_start) filter (where p.part = 'instrument_text') as label_instrument
        , arg_min({{ name_collapse('p.text') }}, p.part_start) filter (where p.part = 'heading_text' and p.level = 0) as heading_0
        , arg_min({{ name_collapse('p.text') }}, p.part_start) filter (where p.part = 'heading_text' and p.level = 1) as heading_1
        , arg_min({{ name_collapse('p.text') }}, p.part_start) filter (where p.part = 'rate_text') as rate_text
        , arg_min({{ name_collapse('p.text') }}, p.part_start) filter (where p.part = 'maturity_text') as maturity_text
    from {{ ref('int_label_part') }} p
    group by 1, 2
)

, label_info as (
    select
        l.accession
        , l.context_id
        , l.row_number as label_row_number
        , l.marker_text as label_marker
        , l.affiliation_text as label_affiliation
        , r.core as label_core
        , o.outcome as label_outcome
        , o.unparsed_reason as label_unparsed_reason
    from {{ ref('int_label') }} l
    left join {{ ref('int_label_read') }} r on r.accession = l.accession and r.context_id = l.context_id
    left join {{ ref('int_label_outcome') }} o on o.accession = l.accession and o.context_id = l.context_id
)

, issuer_pair as (
    -- the same position's issuer on both sides, carried on both fields' rows (the instrument patterns of old_wrong read it)
    select b.accession, b.context_id, nullif(trim(n.value), '') as issuer_new, n.source_read as issuer_source, p.issuer as issuer_production
        , n.reason as issuer_reason
    from base b
    left join prod p on p.accession = b.accession and p.context_id = b.production_context_id
    left join {{ ref('int_name_corrected') }} n on n.accession = b.accession and n.context_id = b.context_id and n.field = 'issuer'
)

, rows_ as (
    select
        b.accession
        , b.context_id
        , f.field
        , f.production_field
        , b.cik
        , b.report_date
        , nullif(trim(n.value), '') as value_new
        , case f.field when 'issuer' then p.issuer else p.instrument_text end as value_production
        , nullif(trim(n.value_read), '') as value_read
        , n.source_read
        , n.status as new_status
        , n.correction_id
        , n.page_value
        , n.differs_from_page
        , case f.field when 'issuer' then lp.label_issuer else lp.label_instrument end as label_value
        , lp.heading_0
        , lp.heading_1
        , lp.rate_text
        , lp.maturity_text
        , li.label_row_number
        , li.label_marker
        , li.label_affiliation
        , li.label_core
        , li.label_outcome
        , li.label_unparsed_reason
        , pg.cut_refusal
        , pg.cell_instrument_tail
        , pg.cell_has_separator
        , w.value as withheld_value
        , ip.issuer_new
        , ip.issuer_source
        , ip.issuer_production
        , ip.issuer_reason
        , p.corrected_fields as production_corrected_fields
    from base b
    cross join (values ('issuer', 'issuer_name'), ('instrument_text', 'instrument_description')) f(field, production_field)
    left join prod p on p.accession = b.accession and p.context_id = b.production_context_id
    left join {{ ref('int_name_corrected') }} n
        on n.accession = b.accession and n.context_id = b.context_id and n.field = f.field
    left join label_part lp on lp.accession = b.accession and lp.context_id = b.context_id
    left join label_info li on li.accession = b.accession and li.context_id = b.context_id
    left join {{ ref('int_page_name_cell') }} pg on pg.accession = b.accession and pg.context_id = b.context_id
    left join {{ ref('int_text_name_withheld') }} w on w.accession = b.accession and w.context_id = b.context_id
    left join issuer_pair ip on ip.accession = b.accession and ip.context_id = b.context_id
)

, parts as (
    select
        r.*
        , case
            when value_new is null and value_production is null then 'both_empty'
            when value_new is null then 'empty_here'
            when value_production is null then 'empty_in_production'
            when value_new = value_production then 'equal'
            else 'differ'
          end as result
        -- loose forms, null read as empty
        , coalesce({{ name_loose('value_new') }}, '') as lo_new
        , coalesce({{ name_loose('value_production') }}, '') as lo_production
        , coalesce({{ name_loose('label_value') }}, '') as lo_label
        , coalesce({{ name_loose('label_core') }}, '') as lo_core
        , coalesce({{ name_loose('label_row_number') }}, '') as lo_row_number
        , coalesce({{ name_loose('label_marker') }}, '') as lo_marker
        , coalesce({{ name_loose('label_affiliation') }}, '') as lo_affiliation
        -- what production's text has after this layer's text, where it starts with it (case ignored) and goes on
        , case
            when value_new is not null and value_production is not null
                 and starts_with(lower(value_production), lower(value_new)) and length(value_production) > length(value_new)
              then substr(value_production, length(value_new) + 1)
          end as production_rest
        -- the rest of the printed issuer after production's shorter issuer, where production's issuer is a strict prefix of it and the
        -- next non-blank character is a punctuation character (a separator, not the next word of a longer name)
        , case
            when issuer_new is not null and issuer_production is not null
                 and starts_with(lower(issuer_new), lower(issuer_production)) and length(issuer_new) > length(issuer_production)
                 and regexp_matches(substr(issuer_new, length(issuer_production) + 1), '^\s*[^\p{L}\p{N}\s]')
              then substr(issuer_new, length(issuer_production) + 1)
          end as issuer_cut_off
    from rows_ r
)

, tests as (
    select
        p.*
        , coalesce(lo_new <> '' and value_new <> value_production and lo_new = lo_production, false) as t_convention
        , coalesce(new_status = 'corrected' and value_new is distinct from value_production, false) as t_warehouse_correction
        , coalesce(list_contains(string_split(coalesce(production_corrected_fields, ''), ';'), production_field)
                   and value_production is distinct from value_read and value_production is distinct from value_new, false)
            as t_production_corrected
        , coalesce(
            production_rest is not null
            and {{ name_rest_is_decoration(name_loose('production_rest'), 'lo_row_number', 'lo_marker', 'lo_affiliation') }}
          , false) as t_row_number_or_marker
        , coalesce(
            value_new is not null and value_production is not null
            and ends_with(lower(value_production), lower(value_new))
            and length(value_production) > length(value_new)
            and lower(trim(substr(value_production, 1, length(value_production) - length(value_new))))
                in (lower(heading_0), lower(heading_1), lower(heading_1 || ' ' || heading_0), lower(heading_0 || ' ' || heading_1))
          , false) as t_heading_text
        , coalesce(
            field = 'instrument_text' and result = 'differ' and (rate_text is not null or maturity_text is not null)
            and lo_production in (
                lo_new || {{ name_loose('rate_text') }}
                , lo_new || {{ name_loose('maturity_text') }}
                , lo_new || {{ name_loose('rate_text') }} || {{ name_loose('maturity_text') }}
                , lo_new || {{ name_loose('maturity_text') }} || {{ name_loose('rate_text') }}
                , lo_label || {{ name_loose('rate_text') }}
                , lo_label || {{ name_loose('maturity_text') }}
                , lo_label || {{ name_loose('rate_text') }} || {{ name_loose('maturity_text') }}
                , lo_label || {{ name_loose('maturity_text') }} || {{ name_loose('rate_text') }})
          , false) as t_rate_text
        , coalesce(
            result = 'differ' and page_value is not null and length(lo_label) >= {{ floor }} and lo_label <> lo_new
            and {{ name_decorated('lo_production', 'lo_label', 'lo_row_number', 'lo_marker', 'lo_affiliation') }}
          , false) as t_keeps_label
        , coalesce(
            field = 'instrument_text' and result = 'differ' and rate_text is null and maturity_text is null
            and length(lo_new) > 0 and length(lo_production) - length(lo_new) >= {{ floor }}
            and starts_with(lo_production, lo_new)
            and ends_with(lo_core, lo_production)
          , false) as t_label_tail
        , coalesce(
            field = 'issuer' and result = 'differ' and source_read = 'page' and cell_has_separator
            and starts_with(lower(value_new), lower(value_production)) and length(value_new) > length(value_production)
            and regexp_matches(substr(value_new, length(value_production) + 1), '^\s*[^\p{L}\p{N}\s]')
          , false) as t_cut_issuer
        , coalesce(
            field = 'instrument_text' and result in ('differ', 'empty_here') and issuer_source = 'page' and cell_has_separator
            and issuer_cut_off is not null
            and {{ name_decorated('lo_production', name_loose('issuer_cut_off') ~ " || lo_new", 'lo_row_number', 'lo_marker', 'lo_affiliation') }}
          , false) as t_cut_instrument
        , coalesce(
            field = 'instrument_text' and result in ('differ', 'empty_here') and lo_affiliation <> ''
            and {{ name_decorated('lo_production', "lo_affiliation || lo_new", 'lo_row_number', 'lo_marker', "''") }}
          , false) as t_old_wrong_affiliation
        , coalesce(
            field = 'instrument_text' and result = 'empty_here' and withheld_value is not null
            and {{ name_decorated('lo_production', name_loose('withheld_value'), 'lo_row_number', 'lo_marker', 'lo_affiliation') }}
          , false) as t_withheld_label
        -- L11 part B: also a row found after corrections that gives no issuer (after_corrections_whole_label)
        , coalesce(issuer_reason in ('no_page_row_whole_label', 'after_corrections_whole_label'), false) as t_whole_label_no_page_row
    from parts p
)

, caused as (
    select
        t.*
        , (t_cut_issuer or t_cut_instrument) and cut_refusal is not null as t_refused_cut
        , (t_cut_issuer or t_cut_instrument) and cut_refusal is null as t_old_wrong_cut
    from tests t
)

, listed as (
    select
        c.*
        , array_to_string(list_filter([
            case when t_convention then 'convention' end
            , case when t_warehouse_correction then 'warehouse_from_correction' end
            , case when t_production_corrected then 'production_corrected' end
            , case when t_row_number_or_marker then 'production_keeps_row_number_or_marker' end
            , case when t_heading_text then 'production_keeps_heading_text' end
            , case when t_rate_text then 'production_instrument_keeps_rate_text' end
            , case when t_keeps_label then 'production_keeps_label' end
            , case when t_label_tail then 'production_instrument_keeps_label_tail' end
            , case when t_old_wrong_cut or t_old_wrong_affiliation then 'old_wrong' end
            , case when t_refused_cut then 'production_cuts_where_page_rule_refuses' end
            , case when t_withheld_label then 'production_instrument_is_withheld_label' end
            , case when t_whole_label_no_page_row then 'warehouse_whole_label_no_page_row' end
          ], x -> x is not null), ',') as tests_matched
        , case
            when result not in ('differ', 'empty_here') then null
            when t_convention then 'convention'
            when t_warehouse_correction then 'warehouse_from_correction'
            when t_production_corrected then 'production_corrected'
            when t_row_number_or_marker then 'production_keeps_row_number_or_marker'
            when t_heading_text then 'production_keeps_heading_text'
            when t_rate_text then 'production_instrument_keeps_rate_text'
            when t_keeps_label then 'production_keeps_label'
            when t_label_tail then 'production_instrument_keeps_label_tail'
            when t_old_wrong_cut or t_old_wrong_affiliation then 'old_wrong'
            when t_refused_cut then 'production_cuts_where_page_rule_refuses'
            when t_withheld_label then 'production_instrument_is_withheld_label'
            when t_whole_label_no_page_row then 'warehouse_whole_label_no_page_row'
            else 'not_yet_explained'
          end as cause
        , case
            when t_old_wrong_cut and field = 'issuer' then 'issuer_cut_inside_printed_name'
            when t_old_wrong_cut then 'instrument_cut_early'
            when t_old_wrong_affiliation then 'instrument_begins_with_affiliation'
          end as old_wrong_pattern_held
    from caused c
)

select
    accession
    , context_id
    , field
    , cik
    , report_date
    , result
    , cause
    , case when cause = 'old_wrong' then old_wrong_pattern_held end as old_wrong_pattern
    , tests_matched
    , value_new
    , value_production
    , value_read
    , source_read
    , new_status
    , correction_id
    , page_value
    , differs_from_page
    , page_value is not distinct from value_production as production_equals_page
    , label_value
    , label_outcome
    , label_unparsed_reason
    , label_row_number
    , label_marker
    , label_affiliation
    , heading_0
    , heading_1
    , rate_text
    , maturity_text
    , cut_refusal
    , cell_instrument_tail
    , cell_has_separator
    , withheld_value
    , issuer_new
    , issuer_production
    , issuer_reason
    , production_corrected_fields
from listed
