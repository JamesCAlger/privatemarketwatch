{#
  page_total_row_core(extra_position_rows): the candidate printed total rows of the schedule tables, one row per printed
  row, as one select (totals slice T4, 2026-11-30: moved out of int_page_total_row unchanged, so the heading model can
  read the same rows without a cycle). The rules are those of int_page_total_row's header: a row of a schedule table
  with a visible, non-nil investment fair-value fact (seed concept_map), that is not a position's printed row, and none
  of whose fair-value contexts has role position or comparative.
  extra_position_rows: a select of (accession, row_index) of further position rows to exclude, written by the caller so the
  ref stays in the calling model: int_page_total_row passes the rows int_name_corrected_page_cell places (after corrections);
  int_page_heading_total passes none (the heading model sits upstream of the corrected page cell, which reads the headings).
  Columns: accession, cik, report_date, schedule_seq, table_index, row_index, row_in_table, context_id, contexts,
  all_contexts, printed_label, label_kind (none, total, cash, other), printed_fair_value.
#}
{% macro page_total_row_core(extra_position_rows=none) %}
with fair_value_placement as (
    select
        p.accession
        , p.row_index
        , p.cell_index
        , p.placement_index
        , p.context_id
        , f.value_numeric
    from {{ ref('stg_filed_fact_placement') }} p
    join {{ ref('stg_filed_fact') }} f on f.accession = p.accession and f.fact_id = p.fact_id
    join {{ ref('concept_map') }} cm
        on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
    where not p.in_hidden and p.row_index is not null and not coalesce(f.is_nil, false)
)

, schedule_row as (
    select distinct c.accession, c.row_index, c.table_index, c.row_in_table, s.schedule_seq, s.cik, s.report_date
    from {{ ref('int_page_cell') }} c
    join {{ ref('int_page_schedule') }} s on s.accession = c.accession and s.table_index = c.table_index
)

, position_row as (
    select accession, row_index from {{ ref('int_page_position') }} where placement_status = 'one_row'
{% if extra_position_rows %}
    union
    {{ extra_position_rows }}
{% endif %}
)

, placed as (
    select v.*, sr.role, sr.role_rule
    from fair_value_placement v
    semi join schedule_row r on r.accession = v.accession and r.row_index = v.row_index
    left join {{ ref('int_source_row') }} sr on sr.accession = v.accession and sr.context_id = v.context_id
)

, candidate_row as (
    select
        accession
        , row_index
        , count(distinct context_id) as contexts
        , arg_min(context_id, [coalesce(cell_index, 999999), placement_index]) as context_id
        , arg_min(value_numeric, [coalesce(cell_index, 999999), placement_index]) as printed_fair_value
        , list_sort(list_distinct(list(context_id))) as all_contexts
    from placed p
    where not exists (select 1 from position_row x where x.accession = p.accession and x.row_index = p.row_index)
    group by 1, 2
    having not bool_or(coalesce(role, '') in ('position', 'comparative'))
)

, first_cell as (
    select accession, row_index, arg_min(text, cell_index) as text
    from {{ ref('int_page_cell') }}
    where text <> ''
    group by 1, 2
)

, labelled as (
    select
        accession
        , row_index
        -- fix round 1: a cell with no letter or digit ('.', '*') is no label either
        , case
            when {{ page_cell_shape('text') }} in ('number', 'percent', 'empty_marker') then null
            when not regexp_matches(text, '[A-Za-z0-9]') then null
            else text
          end as printed_label
    from first_cell
)

, pattern as (
    select
        max(pattern) filter (where pattern_id = 'r4_total') as total_pattern
        , max(pattern) filter (where pattern_id = 'r5_cash_bucket') as cash_pattern
    from {{ ref('role_pattern') }}
)

select
    r.accession
    , r.cik
    , r.report_date
    , r.schedule_seq
    , r.table_index
    , r.row_index
    , r.row_in_table
    , c.context_id
    , c.contexts
    , c.all_contexts
    , l.printed_label
    , case
        when l.printed_label is null then 'none'
        when regexp_matches(lower(l.printed_label), pt.total_pattern) then 'total'
        when regexp_matches(lower(l.printed_label), pt.cash_pattern) then 'cash'
        else 'other'
      end as label_kind
    , c.printed_fair_value
from candidate_row c
join schedule_row r on r.accession = c.accession and r.row_index = c.row_index
cross join pattern pt
left join labelled l on l.accession = c.accession and l.row_index = c.row_index
{% endmacro %}
