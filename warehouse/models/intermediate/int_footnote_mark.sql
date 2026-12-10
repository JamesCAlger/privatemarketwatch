-- The footnote markers printed on the row of each published position, and the footnotes they resolve to (text slice F
-- task F1, 2026-12-10). One row per (accession, context_id, label, mark_place).
--
-- A marker is a bracketed number of one to three digits, '(9)', in a cell the page models read as a footnote-mark cell or
-- as text (a negative amount '(340)' is a number cell and is never a marker).
-- mark_place, a closed list:
--   own_cell      the cell holds only markers (shape footnote_mark): a marker column
--   end_of_cell   the markers end a text cell: 'Conair Holdings LLC(3)(8)'
--   inside_cell   the markers sit inside a text cell: 'Rapid Express Preferred, LLC (4)(7)(22) - Preferred Stock'
--   issuer_row    the position's issuer is carried from a row above (int_page_name_cell.issuer_origin carried) and the
--                 marker is printed in a text cell of that row's issuer column. Whether such a marker is about the
--                 issuer (so about this position) or only about the first position under it differs by filer; it is
--                 kept apart so int_position_footnote can count it against the tags.
-- A bracketed number that is part of a name ('Fund (3) LP') reads as a marker; inside_cell is where that can happen.
-- list_seq       the footnote list the marker is resolved in: the first list (int_footnote_printed.list_seq) whose last
--                footnote is printed after the position's table (the list follows the table, or the table sits inside
--                the list). Null where there is none.
-- footnotes      how many printed footnotes of that list carry the number: 1 is the normal case, 0 an unresolved
--                marker (tests/int_footnote_mark_unresolved_fund_ceiling), 2 or more a number printed twice in one list.
-- Positions with no single printed row (int_page_position.placement_status not one_row) have no row here.
with pos as (
    select accession, context_id, cik, report_date, row_index, table_index
    from {{ ref('int_page_position') }}
    where is_published and placement_status = 'one_row'
)

, issuer as (
    select accession, context_id, issuer_row, rule_id
    from {{ ref('int_page_name_cell') }}
    where issuer_origin = 'carried' and issuer_row is not null
)

, cell_mark as (
    select
        c.accession, c.row_index, c.header_signature
        , case when c.shape = 'footnote_mark' then 'own_cell'
               when regexp_matches(c.text, '\(\s*\d{1,3}\s*\)\s*$') then 'end_of_cell'
               else 'inside_cell' end as cell_place
        , regexp_extract_all(
            case when c.shape = 'footnote_mark' then c.text
                 when regexp_matches(c.text, '\(\s*\d{1,3}\s*\)\s*$')
                     then regexp_extract(c.text, '((?:\s*\(\s*\d{1,3}\s*\))+)\s*$', 1)
                 else c.text end
            , '\(\s*(\d{1,3})\s*\)', 1) as labels
    from {{ ref('int_page_cell_column') }} c
    where c.shape in ('footnote_mark', 'text') and regexp_matches(c.text, '\(\s*\d{1,3}\s*\)')
)

, own as (
    select distinct p.accession, p.context_id, cast(u.label as integer) as label, m.cell_place as mark_place
    from pos p
    join cell_mark m on m.accession = p.accession and m.row_index = p.row_index
    , unnest(m.labels) as u (label)
)

, carried as (
    select distinct p.accession, p.context_id, cast(u.label as integer) as label, 'issuer_row' as mark_place
    from pos p
    join issuer i on i.accession = p.accession and i.context_id = p.context_id
    join {{ ref('int_page_name_rule') }} r on r.rule_id = i.rule_id
    join cell_mark m
        on m.accession = i.accession and m.row_index = i.issuer_row and m.header_signature = r.issuer_column
        and m.cell_place <> 'own_cell'
    , unnest(m.labels) as u (label)
    where i.issuer_row <> p.row_index
)

, mark as (
    select * from own
    union
    select * from carried
)

, list as (
    select accession, list_seq, max(position_table_before) as last_position_table_before
    from {{ ref('int_footnote_printed') }}
    where position_table_before is not null
    group by 1, 2
)

, label_count as (
    select accession, list_seq, label, count(*) as footnotes
    from {{ ref('int_footnote_printed') }}
    group by 1, 2, 3
)

, pos_list as (
    select p.accession, p.context_id, min(l.list_seq) as list_seq
    from pos p
    join list l on l.accession = p.accession and l.last_position_table_before >= p.table_index
    group by 1, 2
)

select
    m.accession
    , m.context_id
    , p.cik
    , p.report_date
    , p.row_index
    , m.label
    , m.mark_place
    , pl.list_seq
    , coalesce(lc.footnotes, 0) as footnotes
from mark m
join pos p on p.accession = m.accession and p.context_id = m.context_id
left join pos_list pl on pl.accession = m.accession and pl.context_id = m.context_id
left join label_count lc on lc.accession = m.accession and lc.list_seq = pl.list_seq and lc.label = m.label
