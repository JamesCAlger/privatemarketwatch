{#-
Totals slice T7 (2026-11-30): the block reconciliation of T6, moved out of int_block_check so that the seeded trial
(int_block_seeded_trial) runs the SAME sums, statuses and hints on a copy of the membership. The rules are documented in
the header of models/intermediate/totals/int_block_check.sql; this macro is that logic, unchanged, with one key added: a
scenario.

Arguments (each a relation or CTE name):
  blocks           int_block's columns (one row per printed total row that is a block)
  scenarios        (scenario_id, accession): each listed filing's blocks are checked once per scenario
  members          int_block_member's columns accession, row_index, schedule_seq, member_kind, member_context_id,
                   member_row_index, member_schedule_seq, is_published, plus scenario_id
  position_values  (scenario_id, accession, context_id, fv decimal(38, 10)): the counted fair value of each position
                   (int_field_corrected, status normalised or corrected); used for members and for the printed rows the
                   hints compare with

What does not depend on the scenario (printing unit, schedule identity, block id, filing role) is computed once per
block. Everything that sums or hints is computed per scenario: members, sums, status, the printed rows' values and the
neighbouring misses (neighbour_offsets pairs blocks of one scenario only).

Returns int_block_check's columns, preceded by scenario_id. int_block_check calls it with one scenario '' over every
filing and drops the column.
-#}
{% macro block_check(blocks, scenarios, members, position_values) %}
with blk as (
    select * from {{ blocks }}
)

, scen as (
    select distinct scenario_id, accession from {{ scenarios }}
)

, agg as (
    select accession, context_id, recognised_by, kinds
    from {{ ref('int_aggregate') }}
)

, unit as (
    select p.accession, p.row_index, p.context_id
        , max(power(10, coalesce(try_cast(p.scale as integer), 0))
            * power(10, -coalesce(length(regexp_extract(p.displayed_text, '\.(\d+)', 1)), 0))) as printing_unit
    from {{ ref('stg_filed_fact_placement') }} p
    join {{ ref('stg_filed_fact') }} f on f.accession = p.accession and f.fact_id = p.fact_id
    join {{ ref('concept_map') }} cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local
        and f.concept_namespace glob cm.namespace_pattern
    semi join blk b on b.accession = p.accession and b.row_index = p.row_index and b.context_id = p.context_id
    where not p.in_hidden and p.row_index is not null
    group by 1, 2, 3
)

, pos_value as (
    select scenario_id, accession, context_id, fv
    from {{ position_values }}
)

, member as (
    select
        m.scenario_id
        , m.accession
        , m.row_index
        , m.schedule_seq
        , m.member_kind
        , m.member_context_id
        , m.member_row_index
        , m.member_schedule_seq
        , m.is_published
        , case when m.member_kind = 'position' then pv.fv else lb.printed_fair_value end as value
    from {{ members }} m
    left join pos_value pv
        on m.member_kind = 'position' and pv.scenario_id = m.scenario_id and pv.accession = m.accession
        and pv.context_id = m.member_context_id
    left join blk lb on m.member_kind = 'line' and lb.accession = m.accession and lb.row_index = m.member_row_index
)

, summed as (
    select
        scenario_id
        , accession
        , row_index
        , count(*) as member_count
        , count(*) filter (where value is null) as members_without_value
        , count(*) filter (where member_kind = 'position' and is_published) as members_published
        , count(*) filter (where member_kind = 'position' and not is_published) as members_unpublished
        , count(*) filter (where member_kind = 'line') as member_lines
        , sum(value) as value_sum
        , coalesce(sum(value) filter (where member_kind = 'position' and not is_published), 0) as unpublished_sum
        , coalesce(sum(value) filter (where member_kind = 'line'), 0) as line_sum
        , min(member_row_index) filter (where member_schedule_seq = schedule_seq) as first_member_row
        , list(member_context_id order by member_schedule_seq, member_row_index, member_context_id) as member_context_ids
    from member
    group by 1, 2, 3
)

-- schedule identity (ruling 19)
, entity_axis as (
    select axis from {{ ref('aggregate_axis') }} where entity_axis
)

, context_entity as (
    select m.accession, m.context_id
        , array_to_string(list_sort(list(distinct regexp_replace(m.member, '^.*:', ''))), '+') as entity
    from {{ ref('stg_filed_context_member') }} m
    join entity_axis e on regexp_replace(m.axis, '^.*:', '') = e.axis
    semi join blk b on b.accession = m.accession
    group by 1, 2
)

, schedule_content as (
    select
        p.accession
        , s.schedule_seq
        , count(*) as positions
        , count(ce.entity) as positions_with_entity
        , count(distinct ce.entity) as entities
        , min(ce.entity) as entity
        , bool_or(p.is_published) as has_published
    from {{ ref('int_page_position') }} p
    join {{ ref('int_page_schedule') }} s on s.accession = p.accession and s.table_index = p.table_index
    left join context_entity ce on ce.accession = p.accession and ce.context_id = p.context_id
    semi join blk b on b.accession = p.accession
    where p.placement_status = 'one_row'
    group by 1, 2
)

, identified as (
    select
        b.accession
        , b.row_index
        , case
            when sc.positions_with_entity = sc.positions and sc.entities = 1 then 'entity_positions'
            when coalesce(sc.has_published, false) then 'fund'
            when sc.entities = 1 then 'entity_some_positions'
            when be.entity is not null then 'entity_block'
            else 'schedule_seq'
          end as schedule_identity_from
        , case
            when sc.positions_with_entity = sc.positions and sc.entities = 1 then 'entity:' || sc.entity
            when coalesce(sc.has_published, false) then 'fund'
            when sc.entities = 1 then 'entity:' || sc.entity
            when be.entity is not null then 'entity:' || be.entity
            else 'schedule:' || cast(b.schedule_seq as varchar)
          end as schedule_identity
    from blk b
    left join schedule_content sc on sc.accession = b.accession and sc.schedule_seq = b.schedule_seq
    left join context_entity be on be.accession = b.accession and be.context_id = b.context_id
)

, keyed as (
    select
        i.*
        , case when count(*) over (partition by b.accession, i.schedule_identity, b.block_key) > 1
            then b.label_key end as id_label_key
    from identified i
    join blk b on b.accession = i.accession and b.row_index = i.row_index
)

, checked as (
    select
        sn.scenario_id
        , b.accession
        , b.cik
        , b.report_date
        , b.schedule_seq
        , k.schedule_identity
        , k.schedule_identity_from
        , b.row_index
        , b.context_id
        , b.block_key
        , b.label_key
        , k.id_label_key
        , left(md5('block|' || b.cik || '|' || cast(b.report_date as varchar) || '|' || k.schedule_identity || '|'
            || b.block_key || coalesce('|' || k.id_label_key, '')), 16) as block_id
        , b.level
        , b.printed_label
        , b.label_kind
        , b.innermost_kind
        , a.recognised_by
        , a.kinds
        , coalesce(h.filing_role, 'unlisted') as filing_role
        , b.membership_status
        , b.membership_source
        , b.open_row_index
        , b.printed_fair_value as filed_value
        , u.printing_unit
        , coalesce(s.member_count, 0) as member_count
        , coalesce(s.members_published, 0) as members_published
        , coalesce(s.members_unpublished, 0) as members_unpublished
        , coalesce(s.member_lines, 0) as member_lines
        , coalesce(s.members_without_value, 0) as members_without_value
        , s.value_sum
        , s.unpublished_sum
        , s.line_sum
        , coalesce(s.first_member_row, b.row_index) as top_row
        , s.member_context_ids
        , case
            when b.membership_status = 'line_item' then 'line_item'
            when b.membership_status = 'no_membership' and b.open_row_index is null then 'no_membership'
            when b.membership_status = 'no_membership' or s.value_sum is null then 'empty'
            when s.members_without_value > 0 then 'partial'
            when s.value_sum = b.printed_fair_value then 'ties'
            else 'not_tied'
          end as status
    from blk b
    join scen sn on sn.accession = b.accession
    join keyed k on k.accession = b.accession and k.row_index = b.row_index
    left join agg a on a.accession = b.accession and a.context_id = b.context_id
    left join {{ ref('stg_totals_holdout') }} h on h.accession = b.accession
    left join unit u on u.accession = b.accession and u.row_index = b.row_index and u.context_id = b.context_id
    left join summed s on s.scenario_id = sn.scenario_id and s.accession = b.accession and s.row_index = b.row_index
)

, valued as (
    select
        *
        , case when status in ('ties', 'not_tied', 'partial', 'empty') then coalesce(value_sum, 0) end as our_sum
        , case when status in ('ties', 'not_tied', 'partial', 'empty') then coalesce(value_sum, 0) - filed_value end
            as difference
    from checked
)

, not_tied as (
    select scenario_id, accession, schedule_seq, row_index, level, top_row, difference, printing_unit
    from valued
    where status = 'not_tied'
)

-- hint equals_one_member
, hint_member as (
    select n.scenario_id, n.accession, n.row_index, list(distinct 'member ' || m.member_context_id) as hit
    from not_tied n
    join member m on m.scenario_id = n.scenario_id and m.accession = n.accession and m.row_index = n.row_index
    where m.value is not null and abs(abs(m.value) - abs(n.difference)) < n.printing_unit
    group by 1, 2, 3
)

-- hint scale_slip_1000 (T7 fix round 1, controller ruling 20): a member whose value, as read, explains the difference
-- as a factor-1,000 slip. Read 1,000 times too large: read = 1,000 * true, so difference = read - true = 0.999 * read.
-- Read 1,000 times too small: read = true / 1,000, so difference = read - true = -999 * read. Within less than one
-- printing unit. Guard: not a member that equals_one_member already names (for |read| under 1,000 units 0.999 * read is
-- within one unit of read itself, so a duplicate or moved small member would match too)
, hint_scale as (
    select n.scenario_id, n.accession, n.row_index, list(distinct 'scale member ' || m.member_context_id) as hit
    from not_tied n
    join member m on m.scenario_id = n.scenario_id and m.accession = n.accession and m.row_index = n.row_index
    where m.value is not null and m.value <> 0
      and (abs(n.difference - 0.999 * m.value) < n.printing_unit or abs(n.difference + 999 * m.value) < n.printing_unit)
      and not abs(abs(m.value) - abs(n.difference)) < n.printing_unit
    group by 1, 2, 3
)

-- hints equals_adjacent_row and equals_row_in_block: printed rows of the block's schedule that are no member
, printed_row as (
    select sn.scenario_id, p.accession, s.schedule_seq, p.row_index, p.context_id, 'position' as row_kind, pv.fv as value
    from {{ ref('int_page_position') }} p
    join {{ ref('int_page_schedule') }} s on s.accession = p.accession and s.table_index = p.table_index
    join scen sn on sn.accession = p.accession
    left join pos_value pv on pv.scenario_id = sn.scenario_id and pv.accession = p.accession and pv.context_id = p.context_id
    where p.placement_status = 'one_row'
    union all
    select sn.scenario_id, c.accession, c.schedule_seq, c.row_index, c.context_id, 'position', pv.fv
    from {{ ref('int_name_corrected_page_cell') }} c
    join scen sn on sn.accession = c.accession
    left join pos_value pv on pv.scenario_id = sn.scenario_id and pv.accession = c.accession and pv.context_id = c.context_id
    where c.row_index is not null
    union all
    select sn.scenario_id, t.accession, t.schedule_seq, t.row_index, t.context_id, 'total', t.printed_fair_value
    from {{ ref('int_page_total_row') }} t
    join scen sn on sn.accession = t.accession
)

, adjacent as (
    select
        n.scenario_id
        , n.accession
        , n.row_index
        , n.difference
        , n.printing_unit
        , r.row_index as adj_row
        , r.context_id as adj_context_id
        , r.row_kind
        , r.value
        , case when r.row_index < n.top_row then 'above' else 'below' end as side
    from not_tied n
    join printed_row r
        on r.scenario_id = n.scenario_id and r.accession = n.accession and r.schedule_seq = n.schedule_seq
        and (r.row_index < n.top_row or r.row_index > n.row_index)
    anti join member m
        on m.scenario_id = n.scenario_id and m.accession = n.accession and m.row_index = n.row_index
        and m.member_context_id = r.context_id
    qualify rank() over (
        partition by n.scenario_id, n.accession, n.row_index, r.row_index < n.top_row, r.row_kind
        order by case when r.row_index < n.top_row then -r.row_index else r.row_index end
    ) = 1
)

, hint_adjacent as (
    select scenario_id, accession, row_index
        , list(distinct side || ' ' || row_kind
            || case when row_kind = 'position' then ' ' || adj_context_id else '' end
            || ' row ' || cast(adj_row as varchar)) as hit
    from adjacent
    where value is not null and abs(abs(value) - abs(difference)) < printing_unit
    group by 1, 2, 3
)

, hint_inside as (
    select n.scenario_id, n.accession, n.row_index
        , list(distinct 'inside ' || r.row_kind
            || case when r.row_kind = 'position' then ' ' || r.context_id else '' end
            || ' row ' || cast(r.row_index as varchar)) as hit
    from not_tied n
    join printed_row r
        on r.scenario_id = n.scenario_id and r.accession = n.accession and r.schedule_seq = n.schedule_seq
        and r.row_index > n.top_row and r.row_index < n.row_index
    anti join member m
        on m.scenario_id = n.scenario_id and m.accession = n.accession and m.row_index = n.row_index
        and m.member_context_id = r.context_id
    where r.value is not null and abs(abs(r.value) - abs(n.difference)) < n.printing_unit
    group by 1, 2, 3
)

-- hint neighbour_offsets
, hint_neighbour as (
    select n.scenario_id, n.accession, n.row_index, list(distinct 'block row ' || cast(o.row_index as varchar)) as hit
    from not_tied n
    join not_tied o
        on o.scenario_id = n.scenario_id and o.accession = n.accession and o.schedule_seq = n.schedule_seq
        and o.level = n.level and o.row_index <> n.row_index
    where abs(n.difference + o.difference) < n.printing_unit
    group by 1, 2, 3
)

, hinted as (
    select
        v.*
        , cast(v.difference / v.printing_unit as double) as difference_units
        , hm.hit as member_hit
        , ha.hit as adjacent_hit
        , hi.hit as inside_hit
        , hn.hit as neighbour_hit
        , hs.hit as scale_hit
    from valued v
    left join hint_member hm
        on hm.scenario_id = v.scenario_id and hm.accession = v.accession and hm.row_index = v.row_index
    left join hint_adjacent ha
        on ha.scenario_id = v.scenario_id and ha.accession = v.accession and ha.row_index = v.row_index
    left join hint_inside hi
        on hi.scenario_id = v.scenario_id and hi.accession = v.accession and hi.row_index = v.row_index
    left join hint_neighbour hn
        on hn.scenario_id = v.scenario_id and hn.accession = v.accession and hn.row_index = v.row_index
    left join hint_scale hs
        on hs.scenario_id = v.scenario_id and hs.accession = v.accession and hs.row_index = v.row_index
)

select
    scenario_id
    , accession
    , cik
    , report_date
    , schedule_seq
    , schedule_identity
    , schedule_identity_from
    , row_index
    , context_id
    , block_key
    , label_key
    , id_label_key
    , block_id
    , level
    , printed_label
    , label_kind
    , innermost_kind
    , recognised_by
    , kinds
    , filing_role
    , membership_status
    , membership_source
    , open_row_index
    , filed_value
    , our_sum
    , member_count
    , members_published
    , members_unpublished
    , member_lines
    , members_without_value
    , unpublished_sum
    , line_sum
    , difference
    , printing_unit
    , difference_units
    , status
    , case when status = 'not_tied' then
        coalesce(nullif(list_filter([
            case when member_hit is not null then 'equals_one_member' end
            , case when adjacent_hit is not null then 'equals_adjacent_row' end
            , case when inside_hit is not null then 'equals_row_in_block' end
            , case when neighbour_hit is not null then 'neighbour_offsets' end
            , case when difference_units = round(difference_units) and round(difference_units) <> 0
                    and round(difference_units) % 1000 = 0 then 'multiple_of_1000' end
            , case when scale_hit is not null then 'scale_slip_1000' end
            , case when abs(difference_units) <= 2 then 'rounding_1_2_units' end
          ], x -> x is not null), []), ['none'])
      end as hints
    , case when status = 'not_tied' then
        list_sort(coalesce(member_hit, []) || coalesce(adjacent_hit, []) || coalesce(inside_hit, [])
            || coalesce(neighbour_hit, []) || coalesce(scale_hit, []))
      end as hint_rows
    , member_context_ids
from hinted
{% endmacro %}
