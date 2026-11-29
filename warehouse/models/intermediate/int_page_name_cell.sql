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
with mark as (
    select pattern from {{ ref('page_name_mark_pattern') }} where pattern_id = 'footnote_digit_mark_trailing'
)

, pos as (
    select
        pp.accession
        , pp.context_id
        , pp.cik
        , pp.report_date
        , pp.placement_status
        , pp.row_index
        , pp.table_index
        , s.schedule_seq
        , s.table_signature
    from {{ ref('int_page_position') }} pp
    left join {{ ref('int_page_schedule') }} s on s.accession = pp.accession and s.table_index = pp.table_index
    where pp.is_published
)

, pos_rule as (
    select p.*, r.rule_id, r.issuer_column, r.instrument_column, r.carry, r.cut_separator, r.cut_occurrence, r.cut_words
        , r.cut_tail_is_name, r.source_grade
    from pos p
    left join {{ ref('int_page_name_rule') }} r
        on r.cik = p.cik and r.table_signature = p.table_signature
        and (r.valid_from is null or p.report_date >= r.valid_from)
        and (r.valid_to is null or p.report_date <= r.valid_to)
)

, schedule_of_position as (
    select distinct accession, schedule_seq from pos_rule where rule_id is not null
)

, tbl as (
    -- every table of those schedules that a rule reads
    select s.accession, s.table_index, s.schedule_seq, r.issuer_column, r.instrument_column
    from {{ ref('int_page_schedule') }} s
    join schedule_of_position sp on sp.accession = s.accession and sp.schedule_seq = s.schedule_seq
    join {{ ref('int_page_name_rule') }} r
        on r.cik = s.cik and r.table_signature = s.table_signature
        and (r.valid_from is null or s.report_date >= r.valid_from)
        and (r.valid_to is null or s.report_date <= r.valid_to)
)

, cell as (
    select
        cc.accession
        , cc.table_index
        , cc.row_index
        , cc.col_start
        , cc.row_fact_count
        , t.schedule_seq
        , cc.header_signature = t.issuer_column as is_issuer
        , trim(regexp_replace(regexp_replace(cc.text, m.pattern, '', 'g'), '\s+', ' ', 'g')) as text
    from {{ ref('int_page_cell_column') }} cc
    join tbl t on t.accession = cc.accession and t.table_index = cc.table_index
    cross join mark m
    where cc.shape <> 'footnote_mark' and cc.header_signature in (t.issuer_column, t.instrument_column)
)

, cell_row as (
    select
        accession
        , schedule_seq
        , table_index
        , row_index
        , max(row_fact_count) as row_fact_count
        , nullif(string_agg(text, ' ' order by col_start) filter (where is_issuer and text <> ''), '') as issuer_cell
        , nullif(string_agg(text, ' ' order by col_start) filter (where not is_issuer and text <> ''), '') as instrument_cell
    from cell
    group by 1, 2, 3, 4
)

, issuer_row as (
    select accession, schedule_seq, row_index, issuer_cell, row_fact_count
    from cell_row
    where issuer_cell is not null and regexp_matches(issuer_cell, '[A-Za-z]')
)

, own as (
    select p.*, c.issuer_cell as own_issuer, c.instrument_cell
    from pos_rule p
    left join cell_row c
        on c.accession = p.accession and c.row_index = p.row_index and p.placement_status = 'one_row'
        and p.rule_id is not null
)

, above as (
    select o.*, i.row_index as above_row, i.issuer_cell as above_issuer, i.row_fact_count as above_facts
    from own o
    asof left join issuer_row i
        on i.accession = o.accession and i.schedule_seq = o.schedule_seq and o.row_index > i.row_index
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

, split as (
    -- the cell split at the rule's separator (a literal text, not a pattern); only for a rule with a cut and an own cell
    select
        a.*
        , a.own_issuer is not null and regexp_matches(a.own_issuer, '[A-Za-z]') as has_own
        , a.own_issuer is not null and a.cut_separator is not null and contains(a.own_issuer, a.cut_separator) as cell_has_separator
        , string_split(a.own_issuer, a.cut_separator) as parts
    from above a
)

, pieces as (
    select
        s.*
        , case when s.cell_has_separator then
            case when s.cut_occurrence = 'last'
                then substr(s.own_issuer, 1, length(s.own_issuer) - length(s.parts[len(s.parts)]) - length(s.cut_separator))
                else s.parts[1] end
          end as head_raw
        , case when s.cell_has_separator then
            case when s.cut_occurrence = 'last'
                then s.parts[len(s.parts)]
                else substr(s.own_issuer, length(s.parts[1]) + length(s.cut_separator) + 1) end
          end as tail_raw
    from split s
)

, cleaned as (
    select
        p.*
        , trim(regexp_replace(regexp_replace(p.head_raw, m.pattern, '', 'g'), '\s+', ' ', 'g')) as head
        , trim(regexp_replace(regexp_replace(p.tail_raw, m.pattern, '', 'g'), '\s+', ' ', 'g')) as tail
    from pieces p cross join mark m
)

, moved as (
    -- L11 A1, the bracket guard (macro label_dash_cut says it in full): the tail's one bracket is its last character and closes a bracket
    -- the head opened, the tail without it holds an instrument word and does not end a company name: cut, the bracket goes back to the issuer
    select
        c.*
        , coalesce(
            c.has_own and c.cut_separator is not null and c.cell_has_separator and c.head <> '' and c.tail like '%)'
            and trim(left(c.tail, length(c.tail) - 1)) <> ''
            and not contains(left(c.tail, length(c.tail) - 1), '(') and not contains(left(c.tail, length(c.tail) - 1), ')')
            and length(c.head) - length(replace(c.head, '(', '')) > length(c.head) - length(replace(c.head, ')', ''))
            and regexp_matches(trim(left(c.tail, length(c.tail) - 1)), c.cut_words)
            and not (c.cut_tail_is_name is not null and regexp_matches(trim(left(c.tail, length(c.tail) - 1)), c.cut_tail_is_name))
          , false) as bracket_moved
    from cleaned c
)

, decided as (
    select
        c.*
        , case when c.bracket_moved then trim(left(c.tail, length(c.tail) - 1)) else c.tail end as tail_pub
        , case
            when not c.has_own or c.cut_separator is null then null
            when not c.cell_has_separator then null
            when c.head = '' or c.tail = '' then 'empty_part'
            when not regexp_matches(c.tail, c.cut_words) then 'no_instrument_word'
            when c.cut_tail_is_name is not null and regexp_matches(c.tail, c.cut_tail_is_name) and not c.bracket_moved then 'tail_is_name'
        end as cut_refusal
    from moved c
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
    , case
        when d.rule_id is null or d.placement_status <> 'one_row' then null
        when d.has_own then case when d.cell_has_separator and d.cut_refusal is null
                                 then d.head || case when d.bracket_moved then ')' else '' end else d.own_issuer end
        when d.carry = 'nearest_issuer_row' and d.above_issuer is not null and d.above_facts > 0 then d.above_issuer
    end as issuer_text
    , case
        when d.rule_id is null or d.placement_status <> 'one_row' then null
        when d.has_own then d.row_index
        when d.carry = 'nearest_issuer_row' and d.above_issuer is not null and d.above_facts > 0 then d.above_row
    end as issuer_row
    , case
        when d.rule_id is null or d.placement_status <> 'one_row' then null
        when d.has_own then 'own'
        when d.carry = 'nearest_issuer_row' and d.above_issuer is not null and d.above_facts > 0 then 'carried'
    end as issuer_origin
    , case
        when d.placement_status <> 'one_row' then 'no_printed_row'
        when d.table_signature is null then 'no_header'
        when d.rule_id is null then 'no_rule'
        when d.has_own then null
        when d.carry = 'nearest_issuer_row' and d.above_issuer is not null and d.above_facts > 0 then null
        when d.carry = 'nearest_issuer_row' and d.above_issuer is not null then 'carry_from_heading'
        else 'no_issuer_cell'
    end as issuer_reason
    , case when d.carry = 'nearest_issuer_row' and not d.has_own and d.above_issuer is not null and d.above_facts = 0
           then d.above_row end as refused_carry_row
    , case when d.carry = 'nearest_issuer_row' and not d.has_own and d.above_issuer is not null and d.above_facts = 0
           then d.above_issuer end as refused_carry_text
    , case
        when d.rule_id is null or d.placement_status <> 'one_row' then null
        when d.has_own and d.cell_has_separator and d.cut_refusal is null then d.tail_pub
        when d.instrument_column is not null and d.instrument_cell is not null
            and regexp_matches(d.instrument_cell, '[A-Za-z]') then d.instrument_cell
    end as instrument_text
    , case
        when d.rule_id is null or d.placement_status <> 'one_row' then null
        when d.has_own and d.cell_has_separator and d.cut_refusal is null then 'cut'
        when d.instrument_column is not null and d.instrument_cell is not null
            and regexp_matches(d.instrument_cell, '[A-Za-z]') then 'column'
    end as instrument_origin
    , case
        when d.rule_id is null or d.placement_status <> 'one_row' or not d.has_own or d.cut_separator is null then null
        when not d.cell_has_separator then 'no_separator'
        when d.cut_refusal is null then 'cut'
        else 'refused'
    end as instrument_cut
    , d.cut_refusal
    , d.bracket_moved
    , case when d.cut_refusal is not null then d.tail end as cell_instrument_tail
    , d.cell_has_separator
    , h.heading_text_0
    , h.heading_text_1
    , h.heading_text_2
    , h.heading_text_3
    , case when d.placement_status = 'one_row' then d.rule_id end as rule_id
    , case when d.placement_status = 'one_row' then d.source_grade end as grade
from decided d
left join heading h on h.accession = d.accession and h.context_id = d.context_id
