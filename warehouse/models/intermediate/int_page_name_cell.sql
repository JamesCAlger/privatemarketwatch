-- Reads the issuer and the instrument from the printed page (text slice L task L4, 2026-11-27; fix round 1: the cut reads the
-- cell alone, controller ruling 18). One row per (accession, context_id) of every published position
-- (int_page_position.is_published), whether or not its row was found.
-- The printed page leads for the issuer and the instrument; the label is the check (owner 2026-11-27, task L5). Nothing in this
-- model reads the label: it does not ref int_label, int_label_read or int_label_part.
--
-- Which printed column holds what is a rule (int_page_name_rule, action label_source: wrapper copies' reading_rules),
-- keyed on the position's table signature and the filing's report date. Nothing about a fund is written here.
-- issuer_text    the issuer as printed: the cells of the rule's issuer column on the row, joined by a space, footnote marks at the
--                end of a cell removed (seed page_name_mark_pattern, row footnote_digit_mark_trailing: bracketed 1 to 3 digit numbers
--                that end the text; a digit bracket inside a name stays; "(dba X)" and "(fka X)" are not marks), white space runs made
--                one space, ends trimmed. No case change, no legal-form stripping. Where the rule cuts the cell, the head.
-- issuer_row     the printed row (stg_filed_document_row.row_index) the issuer was read from.
-- issuer_origin  own      the issuer cell of the position's own row holds a letter.
--                carried  that cell is empty and the rule says carry nearest_issuer_row: the nearest row above it in the same
--                         schedule (int_page_schedule.schedule_seq) with an issuer cell holding a letter, if that row has tagged
--                         facts (row_fact_count > 0). Never across a schedule boundary.
-- issuer_reason  why issuer_text is null, a closed list:
--                no_printed_row   the position has no single printed row (int_page_position.placement_status not one_row)
--                no_header        its table has no header, so no table signature and no rule
--                no_rule          its table signature has no label_source rule in force at the report date
--                no_issuer_cell   own cell empty and the rule does not carry, or nothing above in the schedule has an issuer cell
--                carry_from_heading  the nearest issuer cell above is on a row with no tagged facts (a heading): it never becomes
--                                 an issuer; refused_carry_row and refused_carry_text keep what was refused
-- instrument_text, instrument_origin
--                column   the text of the rule's instrument column on the position's own row (marks at the end removed)
--                cut      the rule has no instrument column and cuts the issuer cell: the tail of the cell (see below)
--                null     otherwise: no instrument text is invented
-- The cut (rules with a `cut` parameter; ruling 18: from the cell alone, never from the label). The rule gives the separator, which
-- occurrence of it is the cut (occurrence first or last; with last, "A - (B) - Class A Units" is issuer "A - (B)"), the instrument
-- words and a tail pattern for a tail that is a name. The cell is split at that occurrence; head and tail have their end marks
-- removed. The cut is made when both parts are not empty, the tail holds an instrument word and the tail does not match the
-- name pattern (a legal-form ending, or a closing bracket with no opening one: the separator sat inside a bracket).
-- instrument_cut cut            issuer_text is the head, instrument_text the tail
--                refused        the cell holds the separator but the cut was refused: issuer_text is the whole cell, and the text
--                               after the separator is kept in cell_instrument_tail with the reason cut_refusal (empty_part,
--                               no_instrument_word, tail_is_name). Nothing printed is dropped.
--                no_separator   the cell holds no separator
-- bracket_moved  (L11 A1) true where the cut moved a closing bracket from the end of the tail back to the issuer, so issuer_text is not a
--                verbatim slice of the cell: "A (B - Class A Units)" is issuer "A (B)", instrument "Class A Units". The guard: the tail's one
--                bracket is its last character and closes a bracket the head opened; the tail without it holds an instrument word and does
--                not end in a legal form (macro label_dash_cut states it, the loader's _source_cut restates it). Otherwise false.
-- cell_has_separator  the issuer cell holds the rule's separator.
-- heading_text_0 to _3  the heading texts above the position by level, copied from int_position_heading; no meaning is decided.
-- rule_id, grade the label_source rule that read the position and its grade; both null where no rule applies.
-- Agreement with the page, the label or production is consistency, not correctness. No page was read by a person.
-- L11 part B (2026-11-29): the read itself is macro page_name_read, the one definition this model and int_name_corrected_page_cell (the
-- positions a correction made published, placed after corrections) both call. This model gives it the published positions of
-- int_page_position (placed by their fair-value fact) and adds the headings. Its output is unchanged row for row by the move
-- (scripts/text/q_l11b_page_cell_except.sql).
with pos as (
    select accession, context_id, cik, report_date, placement_status, row_index, table_index
    from {{ ref('int_page_position') }}
    where is_published
)

, heading as (
    select
        accession
        , context_id
        , max(text) filter (where heading_level = 0) as heading_text_0
        , max(text) filter (where heading_level = 1) as heading_text_1
        , max(text) filter (where heading_level = 2) as heading_text_2
        , max(text) filter (where heading_level = 3) as heading_text_3
    from {{ ref('int_position_heading') }}
    where is_published
    group by 1, 2
)

, page_read as (
    {{ page_name_read('pos') }}
)

select
    d.accession
    , d.context_id
    , d.cik
    , d.report_date
    , d.table_index
    , d.row_index
    , d.table_signature
    , d.schedule_seq
    , d.issuer_text
    , d.issuer_row
    , d.issuer_origin
    , d.issuer_reason
    , d.refused_carry_row
    , d.refused_carry_text
    , d.instrument_text
    , d.instrument_origin
    , d.instrument_cut
    , d.cut_refusal
    , d.bracket_moved
    , d.cell_instrument_tail
    , d.cell_has_separator
    , h.heading_text_0
    , h.heading_text_1
    , h.heading_text_2
    , h.heading_text_3
    , d.rule_id
    , d.grade
from page_read d
left join heading h on h.accession = d.accession and h.context_id = d.context_id
