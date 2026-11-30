-- Totals slice T5: THE acceptance run (run once, after the layout rules were frozen in commit 1e929fca). Every filing of
-- the five funds, reported by its role in scripts/totals/holdout_2026-11-30.csv (fitted, seen, holdout). T6 is not built:
-- this query sums each determined block itself. Read-only. Run from warehouse/.
--   Members: int_block_member. A position counts its corrected fair value (int_field_corrected fair_value, status
--   normalised or corrected; otherwise nothing); a printed line (member_kind line) counts the line row's printed fair
--   value. Printed total: int_block.printed_fair_value. Printing unit: 10^scale times 10^-(digits after the decimal point)
--   of the total's displayed fair-value fact. Tolerance 0 units: tie means the sum equals the printed total exactly.
-- Part 'summary': per fund and role: filings, blocks, determined, tie, not_tied, line_item, no_membership.
-- Part 'no_membership': per fund, role, innermost kind and label kind: blocks with no membership (a layout the rules
--   do not describe, or a rule or step that found no row).
-- Part 'holdout_miss': every HOLDOUT block that is determined and does not tie: the difference (sum minus printed) in
--   printing units, and one_row: the difference equals, within one printing unit, the fair value (either sign) of one
--   position printed in the same schedule between 5 rows above the block's opening (or above the total when it has none)
--   and 5 rows below the total, or of one printed total or line row in that window.
with role as (
    select accession, role from read_csv('scripts/totals/holdout_2026-11-30.csv', all_varchar = true)
)
, unit as (
    select p.accession, p.row_index, p.context_id
        , max(power(10, coalesce(try_cast(p.scale as integer), 0))
            * power(10, -coalesce(length(regexp_extract(p.displayed_text, '\.(\d+)', 1)), 0))) as printing_unit
    from stg_filed_fact_placement p
    join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
    join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local
        and f.concept_namespace glob cm.namespace_pattern
    where not p.in_hidden and p.row_index is not null
    group by 1, 2, 3
)
, pos_value as (
    select accession, context_id, case when status in ('normalised', 'corrected') then value end as fv
    from int_field_corrected where field = 'fair_value'
)
, member_value as (
    select m.accession, m.row_index
        , sum(case when m.member_kind = 'position' then pv.fv else lb.printed_fair_value end) as s
    from int_block_member m
    left join pos_value pv on m.member_kind = 'position' and pv.accession = m.accession and pv.context_id = m.member_context_id
    left join int_block lb on m.member_kind = 'line' and lb.accession = m.accession and lb.row_index = m.member_row_index
    group by 1, 2
)
, res as (
    select b.*, r.role, u.printing_unit, coalesce(v.s, 0) as s, coalesce(v.s, 0) - b.printed_fair_value as diff
    from int_block b
    join role r on r.accession = b.accession
    left join unit u on u.accession = b.accession and u.row_index = b.row_index and u.context_id = b.context_id
    left join member_value v on v.accession = b.accession and v.row_index = b.row_index
)
, position_row as (
    select p.accession, p.context_id, p.row_index, s.schedule_seq, pv.fv
    from int_page_position p
    join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
    left join pos_value pv on pv.accession = p.accession and pv.context_id = p.context_id
    where p.placement_status = 'one_row'
)
, miss as (
    select * from res where role = 'holdout' and membership_status = 'determined' and diff <> 0
)
, one_row as (
    select m.accession, m.row_index, min(x.what) as what
    from miss m
    join (
        select accession, schedule_seq, row_index, fv as v, 'position ' || context_id as what from position_row
        union all
        select accession, schedule_seq, row_index, printed_fair_value, 'printed row ' || row_index from int_block
    ) x on x.accession = m.accession and x.schedule_seq = m.schedule_seq
        and x.row_index between coalesce(m.open_row_index, m.row_index) - 5 and m.row_index + 5
        and x.row_index <> m.row_index
        and abs(abs(x.v) - abs(m.diff)) <= m.printing_unit
    group by 1, 2
)
select 'summary' as part, cik, role, null::varchar as accession, null::integer as row_index
    , count(distinct accession) as filings, count(*) as blocks
    , count(*) filter (where membership_status = 'determined') as determined
    , count(*) filter (where membership_status = 'determined' and diff = 0) as tie
    , count(*) filter (where membership_status = 'determined' and diff <> 0) as not_tied
    , count(*) filter (where membership_status = 'line_item') as line_item
    , count(*) filter (where membership_status = 'no_membership') as no_membership
    , null::varchar as detail, null::double as diff_units, null::varchar as one_row
from res group by cik, role
union all
select 'no_membership', cik, role, null, null, count(distinct accession), count(*), null, null, null, null, null
    , coalesce(innermost_kind, '-') || ' / ' || label_kind || ' / ' || membership_source, null, null
from res where membership_status = 'no_membership' group by cik, role, innermost_kind, label_kind, membership_source
union all
select 'holdout_miss', m.cik, m.role, m.accession, m.row_index, null, m.members, null, null, null, null, null
    , cast(m.report_date as varchar) || ' ' || m.membership_source || ' '
      || coalesce(m.printed_label, '(' || coalesce(m.innermost_kind, '') || ')')[1:70]
    , round(m.diff / m.printing_unit, 1), o.what
from miss m left join one_row o on o.accession = m.accession and o.row_index = m.row_index
order by part desc, cik, role, accession, row_index, detail
