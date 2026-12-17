{#- The printed footnote markers of every cell (text slice F task F1; one definition since the footnote statuses slice, 2026-12-17).
One row per cell that holds a marker: accession, row_index, header_signature, cell_place (own_cell, end_of_cell, inside_cell),
labels. Page layer only. Used by int_footnote_mark and int_undrawn_note_line. -#}
{% macro footnote_cell_mark(cell_column) -%}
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
from {{ cell_column }} c
where c.shape in ('footnote_mark', 'text') and regexp_matches(c.text, '\(\s*\d{1,3}\s*\)')
{%- endmacro %}
