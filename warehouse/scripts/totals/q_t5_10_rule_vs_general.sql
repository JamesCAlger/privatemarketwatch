-- T5 fix round 1 (review Important 1; pattern: the reviewer's scratch r2_rule_over_general.sql and r3_rule_vs_general_tie.sql):
-- blocks a fund layout rule opened (int_block_open.open_rule_id) where a general step also applies (general_open_row: fund
-- total -1, or T4's matched heading taken back over its continuation chain). Does the block tie as built (int_block_member,
-- summed as q_t5_acceptance.sql) and would it tie under the general step alone (positions between general_open_row and the
-- total)? Part 'count': per fund, role, rule layout, outcome. Part 'case': every block where the two differ (rule ties and
-- general does not, or the reverse), with the block's source. Read-only. Run from warehouse/.
with role as (
    select accession, role from read_csv('scripts/totals/holdout_2026-11-30.csv', all_varchar = true)
)
, pv as (
    select accession, context_id, case when status in ('normalised', 'corrected') then value end as fv
    from int_field_corrected where field = 'fair_value'
)
, pos as (
    select p.accession, p.context_id, p.row_index, s.schedule_seq
    from int_page_position p join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
    where p.placement_status = 'one_row'
    union
    select accession, context_id, row_index, schedule_seq from int_name_corrected_page_cell where row_index is not null
)
, blk as (
    select o.*, b.membership_status, b.membership_source, b.members
    from int_block_open o
    join int_block b on b.accession = o.accession and b.row_index = o.row_index
    where o.open_rule_id is not null and o.general_open_row is not null and not o.is_line_item
)
, built as (
    select m.accession, m.row_index, sum(case when m.member_kind = 'position' then pv.fv else lb.printed_fair_value end) as s
    from int_block_member m
    semi join blk b on b.accession = m.accession and b.row_index = m.row_index
    left join pv on m.member_kind = 'position' and pv.accession = m.accession and pv.context_id = m.member_context_id
    left join int_block lb on m.member_kind = 'line' and lb.accession = m.accession and lb.row_index = m.member_row_index
    group by 1, 2
)
, general as (
    select b.accession, b.row_index, sum(pv.fv) as s, count(p.context_id) as n
    from blk b
    join pos p on p.accession = b.accession and p.schedule_seq = b.schedule_seq
        and p.row_index > b.general_open_row and p.row_index < b.row_index
    left join pv on pv.accession = p.accession and pv.context_id = p.context_id
    group by 1, 2
)
, res as (
    select b.cik, r.role, b.accession, b.report_date, b.row_index, b.open_by, b.membership_source, b.printed_label
        , b.membership_status = 'determined' and coalesce(bu.s, 0) = b.printed_fair_value as built_ties
        , coalesce(g.n, 0) > 0 and g.s = b.printed_fair_value as general_ties
    from blk b
    join role r on r.accession = b.accession
    left join built bu on bu.accession = b.accession and bu.row_index = b.row_index
    left join general g on g.accession = b.accession and g.row_index = b.row_index
)
select 'count' as part, cik, role, open_by
    , case when built_ties and general_ties then 'both tie'
           when built_ties then 'rule ties, general does not'
           when general_ties then 'general ties, rule does not'
           else 'neither ties' end as outcome
    , count(*) as n, null::varchar as accession, null::integer as row_index, null::varchar as detail
from res group by all
union all
select 'case', cik, role, open_by
    , case when built_ties then 'rule ties, general does not' else 'general ties, rule does not' end
    , null, accession, row_index
    , cast(report_date as varchar) || ' ' || membership_source || ' ' || coalesce(printed_label, '(unlabelled)')[1:60]
from res where built_ties <> general_ties
order by part desc, cik, role, open_by, outcome, accession, row_index
