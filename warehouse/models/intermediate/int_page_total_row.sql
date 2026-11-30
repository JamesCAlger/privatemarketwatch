-- Totals slice T3 (2026-11-30): the printed total rows of the schedule tables, labelled or not, joined to their
-- aggregate. One row per printed row (accession, row_index; schedule_seq and table_index as the page models name them).
-- Decides no role and changes no amount. Counts: docs/baseline_totals_2026-11-30.md section "T3: printed total rows".
--
-- A printed total row: a row of a schedule table (int_page_schedule) where the filed layer places a VISIBLE investment
--   fair-value fact (concept through seed concept_map, not in_hidden, not nil), that is not the printed row of any
--   position (int_page_position one_row, published or not, controller ruling R13; or a row int_name_corrected_page_cell
--   places), and none of whose fair-value contexts has role position or comparative (ruling R11: those rows are position
--   rows; a total tagged on a position context is missed here).
-- context_id: the row's fair-value context. Where more than one context has a fair-value fact on the row, the
--   placement model cannot tell which is the row's fair-value cell (it gives cells, not columns): the context of the
--   first placed fact (cell, then placement order) is named, the others listed in also_contexts, status several_contexts.
-- printed_label: the first non-empty cell (int_page_cell), or null when its shape (macro page_cell_shape) is number,
--   percent or empty_marker (a '$' alone is an empty_marker), or holds no letter or digit (fix round 1): an unlabelled
--   subtotal.
-- label_kind: none (no label); total (the label matches seed role_pattern r4_total); cash (it matches r5_cash_bucket);
--   other. Lowercased, as the role rules read a label segment.
-- printed_fair_value: the value of the context's first placed fair-value fact on the row.
-- status (rulings R11 to R13):
--   several_contexts       more than one fair-value context on the row
--   aggregate              the context is an aggregate (any rule); level, kinds, members, twin_of, block_key from
--                          int_aggregate
--   context_unresolved     the context's role is unresolved (a finding, int_page_total_row_finding)
--   not_period_end         role not_schedule, the context's instant is not the report date (a count)
--   entity_schedule_total  role not_schedule, the context carries an entity axis (seed aggregate_axis.entity_axis) and
--                          the row is not in the filing's first schedule and its schedule holds no published position's
--                          printed row (controller ruling 14, fix round 1): a JV or subsidiary schedule's own total,
--                          kept not_schedule by ruling R7 (a count). An entity-axis total inside the fund's schedule is
--                          context_not_aggregate (a finding).
--   context_not_aggregate  any other role (a finding)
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
    union
    select accession, row_index from {{ ref('int_name_corrected_page_cell') }} where row_index is not null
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

, published_schedule as (
    -- fix round 1 (controller ruling 14): a schedule that holds a published position's printed row is the fund's own
    select distinct p.accession, s.schedule_seq
    from {{ ref('int_page_position') }} p
    join {{ ref('int_page_schedule') }} s on s.accession = p.accession and s.table_index = p.table_index
    where p.is_published and p.placement_status = 'one_row'
)

, pattern as (
    select
        max(pattern) filter (where pattern_id = 'r4_total') as total_pattern
        , max(pattern) filter (where pattern_id = 'r5_cash_bucket') as cash_pattern
    from {{ ref('role_pattern') }}
)

, entity_context as (
    select distinct m.accession, m.context_id
    from {{ ref('stg_filed_context_member') }} m
    join {{ ref('aggregate_axis') }} a on a.axis = regexp_replace(m.axis, '^.*:', '') and a.entity_axis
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
    , c.contexts as contexts_on_row
    , list_filter(c.all_contexts, x -> x <> c.context_id) as also_contexts
    , l.printed_label
    , case
        when l.printed_label is null then 'none'
        when regexp_matches(lower(l.printed_label), pt.total_pattern) then 'total'
        when regexp_matches(lower(l.printed_label), pt.cash_pattern) then 'cash'
        else 'other'
      end as label_kind
    , c.printed_fair_value
    , sr.role
    , sr.role_rule
    , case
        when c.contexts > 1 then 'several_contexts'
        when sr.role = 'aggregate' then 'aggregate'
        when sr.role = 'unresolved' then 'context_unresolved'
        when sr.role = 'not_schedule' and ctx.instant_date is distinct from r.report_date then 'not_period_end'
        when sr.role = 'not_schedule' and e.context_id is not null and r.schedule_seq > 1 and ps.accession is null
            then 'entity_schedule_total'
        else 'context_not_aggregate'
      end as status
    , a.recognised_by
    , a.level
    , a.kinds
    , a.members
    , a.twin_of
    , a.block_key
from candidate_row c
join schedule_row r on r.accession = c.accession and r.row_index = c.row_index
cross join pattern pt
left join labelled l on l.accession = c.accession and l.row_index = c.row_index
left join {{ ref('int_source_row') }} sr on sr.accession = c.accession and sr.context_id = c.context_id
left join {{ ref('stg_filed_context') }} ctx on ctx.accession = c.accession and ctx.context_id = c.context_id
left join entity_context e on e.accession = c.accession and e.context_id = c.context_id
left join published_schedule ps on ps.accession = r.accession and ps.schedule_seq = r.schedule_seq
left join {{ ref('int_aggregate') }} a on a.accession = c.accession and a.context_id = c.context_id
