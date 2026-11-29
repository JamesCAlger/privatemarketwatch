{#
  Text slice L task L11 part B (2026-11-29, controller ruling: one definition): the page read of the issuer and the instrument from one
  printed row, shared by int_page_name_cell (positions placed by their fair-value fact, before corrections) and int_name_corrected_page_cell
  (positions a correction made published, placed after corrections). The logic is the one int_page_name_cell has carried since task L4 and
  L11 A1, moved here unchanged; int_page_name_cell's columns say what each output means.

  page_name_read(pos): pos is a relation (a CTE name) with one row per position and the columns accession, context_id, cik, report_date,
  placement_status ('one_row' or another status), row_index and table_index (the printed row and its table; null unless one_row).
  Returns one row per row of pos with the columns accession, context_id, cik, report_date, table_index, row_index, table_signature,
  schedule_seq, issuer_text, issuer_row, issuer_origin, issuer_reason, refused_carry_row, refused_carry_text, instrument_text,
  instrument_origin, instrument_cut, cut_refusal, bracket_moved, cell_instrument_tail, cell_has_separator, rule_id, grade.
  The rule (int_page_name_rule) is found by the row's table signature and the report date; the cells by column (int_page_cell_column); a
  carry reads the nearest issuer row above in the same schedule (int_page_schedule) with tagged facts; a cut reads the cell alone, with the
  bracket guard of L11 A1 (macro label_dash_cut states it in full; the loader's _source_cut restates it). Nothing here reads a label or a
  correction. Agreement with the page, the label or production is consistency, not correctness. No page was read by a person.
#}
{% macro page_name_read(pos) %}
with mark as (
    select pattern from {{ ref('page_name_mark_pattern') }} where pattern_id = 'footnote_digit_mark_trailing'
)

, pos_sched as (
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
    from {{ pos }} pp
    left join {{ ref('int_page_schedule') }} s on s.accession = pp.accession and s.table_index = pp.table_index
)

, pos_rule as (
    select p.*, r.rule_id, r.issuer_column, r.instrument_column, r.carry, r.cut_separator, r.cut_occurrence, r.cut_words
        , r.cut_tail_is_name, r.source_grade
    from pos_sched p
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
    , case when d.placement_status = 'one_row' then d.rule_id end as rule_id
    , case when d.placement_status = 'one_row' then d.source_grade end as grade
from decided d
{% endmacro %}
