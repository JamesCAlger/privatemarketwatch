{#
  position_heading(placed): the headings kept above each placed position, one row per (accession, context_id, heading_level).
  The body of int_position_heading (text slice P4, fix rounds 1 and 2; totals slice T4 defect 1), moved here unchanged in text
  slice I task I2 (2026-12-07) so that int_industry_corrected_page reads the positions placed after corrections through the
  same definition (pattern of macro page_name_read, L11 part B).

  placed: a relation (CTE name) with accession, context_id, is_published, row_index, table_index, schedule_seq: one printed row
  per position. Called as a subquery: `( {{ position_heading('placed_position') }} )`.

  For each level L from 0 to 3 (int_page_heading.level): the nearest heading at level L above the position in the same filing
  and schedule, dropped if a heading of a higher level that is not a continuation lies between, or a total row of
  int_page_heading_close with close_level >= L lies between (a heading printed on the total's own row is kept). heading_rank 1
  is the kept heading nearest the position. A position with no heading kept has no row.
#}
{% macro position_heading(placed) %}
with heading as (
    select accession, schedule_seq, row_index, table_index, col_start, text, is_continued, is_continuation, run_length
        , depth_from_bottom, level
    from {{ ref('int_page_heading') }}
)

, closing as (
    select accession, schedule_seq, row_index, close_level
    from {{ ref('int_page_heading_close') }}
    where close_level is not null
)

{% for l in range(4) %}
, at_level_{{ l }} as (
    select p.*, h.row_index as heading_row_index
    from {{ placed }} p
    asof join (select * from heading where level = {{ l }}) h
        on h.accession = p.accession and h.schedule_seq = p.schedule_seq and h.row_index < p.row_index
)

, reset_{{ l }} as (
    select p.accession, p.context_id, h.row_index as reset_row_index
    from {{ placed }} p
    asof join (select * from heading where level > {{ l }} and not is_continuation) h
        on h.accession = p.accession and h.schedule_seq = p.schedule_seq and h.row_index < p.row_index
)

, close_{{ l }} as (
    -- T4: the nearest printed total row above that closes level {{ l }}
    select p.accession, p.context_id, c.row_index as close_row_index
    from {{ placed }} p
    asof join (select * from closing where close_level >= {{ l }}) c
        on c.accession = p.accession and c.schedule_seq = p.schedule_seq and c.row_index < p.row_index
)
{% endfor %}

, kept as (
{% for l in range(4) %}
    select a.accession, a.context_id, a.is_published, a.row_index, a.table_index, {{ l }} as heading_level
        , a.heading_row_index
    from at_level_{{ l }} a
    left join reset_{{ l }} r on r.accession = a.accession and r.context_id = a.context_id
    left join close_{{ l }} c on c.accession = a.accession and c.context_id = a.context_id
    where (r.reset_row_index is null or a.heading_row_index > r.reset_row_index)
      -- a heading on the total's own row (a heading row that carries its block's total, defect 2) opens below it
      and (c.close_row_index is null or a.heading_row_index >= c.close_row_index)
    {% if not loop.last %}union all{% endif %}
{% endfor %}
)

select
    k.accession
    , k.context_id
    , k.is_published
    , k.heading_level
    , row_number() over (partition by k.accession, k.context_id order by k.heading_row_index desc) as heading_rank
    , k.heading_row_index
    , h.table_index as heading_table_index
    , k.row_index - k.heading_row_index as distance_rows
    , h.table_index = k.table_index as same_table
    , h.col_start
    , h.text
    , h.is_continued
    , h.is_continuation
    , h.run_length
    , h.depth_from_bottom
from kept k
join heading h on h.accession = k.accession and h.row_index = k.heading_row_index
{% endmacro %}
