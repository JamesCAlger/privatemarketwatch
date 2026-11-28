-- Reads the issuer and the instrument from the printed page (text slice L task L4, 2026-11-27). One row per
-- (accession, context_id) of every published position (int_page_position.is_published), whether or not its row was found.
-- The printed page leads for the issuer and the instrument; the label is the check (owner 2026-11-27, task L5).
--
-- Which printed column holds what is a rule (int_page_name_rule, action label_source: wrapper copies' reading_rules),
-- keyed on the position's table signature and the filing's report date. Nothing about a fund is written here.
-- issuer_text    the issuer as printed: the cells of the rule's issuer column on the row, joined by a space, footnote marks
--                removed (seed page_name_mark_pattern: a bracketed 1 to 3 digit number; "(dba X)" and "(fka X)" are not marks),
--                white space runs made one space, ends trimmed. No case change, no legal-form stripping.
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
--                column   the text of the rule's instrument column on the position's own row (marks removed)
--                cut      the rule has no instrument column and cuts the issuer cell (instrument_cut cut): the text after the
--                         separator, taken from the label rule's cut (int_label_part) where the label's core equals the cell
--                null     otherwise: no instrument text is invented
-- instrument_cut (rules with a cut only; null for the others)
--                cut                the cell equals the label's core, the label rule cut it into issuer and instrument, and the
--                                   text after the separator holds an instrument word: issuer_text is the part before it
--                guard_refused      the cell equals the core and the label rule cut it, but the text after the separator holds no
--                                   instrument word (a name printed with a dash): not cut
--                label_differs      the cell does not equal the label's core: no cut, the whole cell is the issuer (task L6 lists
--                                   those that hold the separator: cell_has_separator)
--                separator_not_cut  the cell equals the core and holds the separator but the label rule made no instrument part
--                no_separator       the cell holds no separator
-- cell_has_separator  the issuer cell holds the rule's separator (rules with a cut).
-- heading_text_0 to _3  the heading texts above the position by level, copied from int_position_heading; no meaning is decided.
-- rule_id, grade the label_source rule that read the position and its grade; both null where no rule applies.
-- Agreement with the page, the label or production is consistency, not correctness. No page was read by a person.
with mark as (
    select pattern from {{ ref('page_name_mark_pattern') }} where pattern_id = 'footnote_digit_mark'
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
    select p.*, r.rule_id, r.issuer_column, r.instrument_column, r.carry, r.cut_separator, r.cut_words, r.source_grade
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

, label as (
    select
        r.accession
        , r.context_id
        , regexp_replace(trim(r.core), '\s+', ' ', 'g') as core
        , regexp_replace(trim(max(p.text) filter (where p.part = 'issuer')), '\s+', ' ', 'g') as label_issuer
        , regexp_replace(trim(max(p.text) filter (where p.part = 'instrument_text')), '\s+', ' ', 'g') as label_instrument
    from {{ ref('int_label_read') }} r
    left join {{ ref('int_label_part') }} p on p.accession = r.accession and p.context_id = r.context_id
    group by r.accession, r.context_id, r.core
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

, read as (
    select
        a.*
        , l.label_issuer
        , l.label_instrument
        , a.own_issuer is not null and regexp_matches(a.own_issuer, '[A-Za-z]') as has_own
        , a.own_issuer is not null and a.cut_separator is not null
            and contains(a.own_issuer, a.cut_separator) as cell_has_separator
        , a.own_issuer is not null and a.cut_separator is not null and l.core = a.own_issuer as label_equals_cell
    from above a
    left join label l on l.accession = a.accession and l.context_id = a.context_id
)

, decided as (
    select
        r.*
        , case
            when not has_own or cut_separator is null then null
            when not label_equals_cell then 'label_differs'
            when label_instrument is not null and ends_with(own_issuer, label_instrument)
                then case when regexp_matches(label_instrument, cut_words) then 'cut' else 'guard_refused' end
            when cell_has_separator then 'separator_not_cut'
            else 'no_separator'
        end as instrument_cut
    from read r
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
        when d.has_own then case when d.instrument_cut = 'cut' then d.label_issuer else d.own_issuer end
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
        when d.instrument_cut = 'cut' then d.label_instrument
        when d.instrument_column is not null and d.instrument_cell is not null
            and regexp_matches(d.instrument_cell, '[A-Za-z]') then d.instrument_cell
    end as instrument_text
    , case
        when d.rule_id is null or d.placement_status <> 'one_row' then null
        when d.instrument_cut = 'cut' then 'cut'
        when d.instrument_column is not null and d.instrument_cell is not null
            and regexp_matches(d.instrument_cell, '[A-Za-z]') then 'column'
    end as instrument_origin
    , d.instrument_cut
    , d.cell_has_separator
    , h.heading_text_0
    , h.heading_text_1
    , h.heading_text_2
    , h.heading_text_3
    , case when d.placement_status = 'one_row' then d.rule_id end as rule_id
    , case when d.placement_status = 'one_row' then d.source_grade end as grade
from decided d
left join heading h on h.accession = d.accession and h.context_id = d.context_id
