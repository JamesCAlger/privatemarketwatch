-- Totals slice T6 (2026-11-30): the block reconciliation. One row per int_block row (a printed total row of status
-- aggregate whose aggregate is not a twin): the printed total, the sum of the block's members, the difference in
-- printing units, a status and computed hints. Tolerance 0 printing units (owner, 2026-11-30). Nothing is corrected from
-- a total and no difference is plugged: a block that does not tie is a finding (int_block_finding).
--
-- BASIS: PRINTED. The members are int_block_member's: the printed position rows after corrections, published or not
-- (T5 ruling 1), and printed lines. An unpublished printed position (in the filings read, the joint venture schedules'
-- positions) counts its corrected fair value like a published one; members_unpublished and unpublished_sum show how much
-- of our_sum they are. The published basis is task T10's.
--
-- filed_value   the printed total's fair value (int_block.printed_fair_value, the context's first placed fact, as filed)
-- our_sum       the members' fair value after corrections: a position counts int_field_corrected fair_value when its
--               status is normalised or corrected, otherwise nothing (members_without_value counts those); a printed
--               line counts the line row's printed fair value. Summed as decimal(38, 10), so the sum is exact and does
--               not depend on the order of summing. Null unless the status is ties, not_tied, partial or empty.
-- difference    our_sum minus filed_value
-- printing_unit the unit the total is printed in: 10^scale times 10^-(digits after the decimal point) of the total's
--               displayed fair-value fact (the largest over its placements on the row), as T5's acceptance query derives it
-- status        line_item (a printed line, never tied or not tied); no_membership (nothing decided the block: one finding
--               per fund and layout); empty (an opening was decided but there is no member, or no member carries a
--               counted value; a finding); partial (fix round 1: some members carry a counted value and some do not, so
--               the block can neither tie nor miss; a finding); ties (every member counted, difference exactly 0);
--               not_tied (every member counted, difference not 0: a finding). None empty or partial today.
-- hints         not_tied rows only; computed, never judged; a list, several may apply, ['none'] when none does:
--   equals_one_member     |difference| equals one member's |value| (position or line), within less than one printing unit
--   equals_adjacent_row   |difference| equals the |value| of a printed row next to the block that is not a member: in the
--                         block's schedule, the nearest printed position row and the nearest printed total row above the
--                         block's first member (above the total row when no member sits in its schedule), and the nearest
--                         of each below the total row; within less than one printing unit
--   equals_row_in_block   (fix round 1, controller ruling 18) |difference| equals the |value| of a printed row INSIDE the
--                         block's span (after its first member row in the schedule, before the total row) that is not a
--                         member: a printed position row or a printed total row; within less than one printing unit
--   neighbour_offsets     another not_tied block of the same level in the same schedule of the filing has the opposite
--                         difference (the two differences add to less than one printing unit)
--   multiple_of_1000      difference_units is a whole, non-zero multiple of 1,000 (a scale slip)
--   rounding_1_2_units    |difference_units| is at most 2 (a hint, not a tolerance: the block is still not_tied)
-- hint_rows     what each hint matched: 'member <context>', 'above|below position <context> row <n>', 'above|below
--               total row <n>', 'inside position <context> row <n>', 'inside total row <n>', 'block row <n>' (the neighbour)
-- filing_role   fitted, seen or holdout (stg_totals_holdout, the T0 record); 'unlisted' for a filing not in it
--
-- Block identity (fix round 1, controller ruling 19), for the finding id; it must survive a re-filed quarter, so it holds
-- no accession, no row and no table ordinal:
--   schedule_identity       which schedule of the filing the block is in, by what it holds, not by its ordinal:
--     'entity:<members>'    every printed position of the schedule carries the same entity member (seed aggregate_axis,
--                           entity_axis; a JV's or subsidiary's own schedule)                       (from entity_positions)
--     'fund'                otherwise, the schedule prints a published position (the fund's own schedule)   (from fund)
--     'entity:<members>'    otherwise, the schedule's positions carry one entity member set     (from entity_some_positions)
--     'entity:<members>'    otherwise, the block's own context carries an entity member              (from entity_block)
--     'schedule:<seq>'      otherwise the ordinal (a fallback that does not survive a reordering)    (from schedule_seq)
--   id_label_key            the printed label's key (int_block label_key), only when two blocks of one filing share
--                           (schedule_identity, block_key) (one aggregate context printed under two labels); else null.
--                           Counted within the filing, so the same block in an original and a re-filed filing keeps one id.
--                           A label reworded in a re-filing then gives a new id.
--   block_id                first 16 hex characters of md5('block' | cik | report_date | schedule_identity | block_key
--                           [ | id_label_key ]). Unique over all blocks (test, error).
with blk as (
    select * from {{ ref('int_block') }}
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
    select accession, context_id, cast(value as decimal(38, 10)) as fv
    from {{ ref('int_field_corrected') }}
    where field = 'fair_value' and status in ('normalised', 'corrected')
)

, member as (
    select
        m.accession
        , m.row_index
        , m.schedule_seq
        , m.member_kind
        , m.member_context_id
        , m.member_row_index
        , m.member_schedule_seq
        , m.is_published
        , case when m.member_kind = 'position' then pv.fv else lb.printed_fair_value end as value
    from {{ ref('int_block_member') }} m
    left join pos_value pv
        on m.member_kind = 'position' and pv.accession = m.accession and pv.context_id = m.member_context_id
    left join blk lb on m.member_kind = 'line' and lb.accession = m.accession and lb.row_index = m.member_row_index
)

, summed as (
    select
        accession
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
    group by 1, 2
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
        b.accession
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
    join keyed k on k.accession = b.accession and k.row_index = b.row_index
    left join agg a on a.accession = b.accession and a.context_id = b.context_id
    left join {{ ref('stg_totals_holdout') }} h on h.accession = b.accession
    left join unit u on u.accession = b.accession and u.row_index = b.row_index and u.context_id = b.context_id
    left join summed s on s.accession = b.accession and s.row_index = b.row_index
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
    select accession, schedule_seq, row_index, level, top_row, difference, printing_unit
    from valued
    where status = 'not_tied'
)

-- hint equals_one_member
, hint_member as (
    select n.accession, n.row_index, list(distinct 'member ' || m.member_context_id) as hit
    from not_tied n
    join member m on m.accession = n.accession and m.row_index = n.row_index
    where m.value is not null and abs(abs(m.value) - abs(n.difference)) < n.printing_unit
    group by 1, 2
)

-- hints equals_adjacent_row and equals_row_in_block: printed rows of the block's schedule that are no member
, printed_row as (
    select p.accession, s.schedule_seq, p.row_index, p.context_id, 'position' as row_kind, pv.fv as value
    from {{ ref('int_page_position') }} p
    join {{ ref('int_page_schedule') }} s on s.accession = p.accession and s.table_index = p.table_index
    left join pos_value pv on pv.accession = p.accession and pv.context_id = p.context_id
    where p.placement_status = 'one_row'
    union all
    select c.accession, c.schedule_seq, c.row_index, c.context_id, 'position', pv.fv
    from {{ ref('int_name_corrected_page_cell') }} c
    left join pos_value pv on pv.accession = c.accession and pv.context_id = c.context_id
    where c.row_index is not null
    union all
    select accession, schedule_seq, row_index, context_id, 'total', printed_fair_value
    from {{ ref('int_page_total_row') }}
)

, adjacent as (
    select
        n.accession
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
        on r.accession = n.accession and r.schedule_seq = n.schedule_seq
        and (r.row_index < n.top_row or r.row_index > n.row_index)
    anti join member m
        on m.accession = n.accession and m.row_index = n.row_index and m.member_context_id = r.context_id
    qualify rank() over (
        partition by n.accession, n.row_index, r.row_index < n.top_row, r.row_kind
        order by case when r.row_index < n.top_row then -r.row_index else r.row_index end
    ) = 1
)

, hint_adjacent as (
    select accession, row_index
        , list(distinct side || ' ' || row_kind
            || case when row_kind = 'position' then ' ' || adj_context_id else '' end
            || ' row ' || cast(adj_row as varchar)) as hit
    from adjacent
    where value is not null and abs(abs(value) - abs(difference)) < printing_unit
    group by 1, 2
)

, hint_inside as (
    select n.accession, n.row_index
        , list(distinct 'inside ' || r.row_kind
            || case when r.row_kind = 'position' then ' ' || r.context_id else '' end
            || ' row ' || cast(r.row_index as varchar)) as hit
    from not_tied n
    join printed_row r
        on r.accession = n.accession and r.schedule_seq = n.schedule_seq
        and r.row_index > n.top_row and r.row_index < n.row_index
    anti join member m
        on m.accession = n.accession and m.row_index = n.row_index and m.member_context_id = r.context_id
    where r.value is not null and abs(abs(r.value) - abs(n.difference)) < n.printing_unit
    group by 1, 2
)

-- hint neighbour_offsets
, hint_neighbour as (
    select n.accession, n.row_index, list(distinct 'block row ' || cast(o.row_index as varchar)) as hit
    from not_tied n
    join not_tied o
        on o.accession = n.accession and o.schedule_seq = n.schedule_seq and o.level = n.level
        and o.row_index <> n.row_index
    where abs(n.difference + o.difference) < n.printing_unit
    group by 1, 2
)

, hinted as (
    select
        v.*
        , cast(v.difference / v.printing_unit as double) as difference_units
        , hm.hit as member_hit
        , ha.hit as adjacent_hit
        , hi.hit as inside_hit
        , hn.hit as neighbour_hit
    from valued v
    left join hint_member hm on hm.accession = v.accession and hm.row_index = v.row_index
    left join hint_adjacent ha on ha.accession = v.accession and ha.row_index = v.row_index
    left join hint_inside hi on hi.accession = v.accession and hi.row_index = v.row_index
    left join hint_neighbour hn on hn.accession = v.accession and hn.row_index = v.row_index
)

select
    accession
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
            , case when abs(difference_units) <= 2 then 'rounding_1_2_units' end
          ], x -> x is not null), []), ['none'])
      end as hints
    , case when status = 'not_tied' then
        list_sort(coalesce(member_hit, []) || coalesce(adjacent_hit, []) || coalesce(inside_hit, [])
            || coalesce(neighbour_hit, []))
      end as hint_rows
    , member_context_ids
from hinted
