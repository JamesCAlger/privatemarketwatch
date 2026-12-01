-- T5 fix round 1: every block of int_block with its role, status, source, member count and difference (members' sum minus
-- the printed total, as q_t5_acceptance.sql sums), one row per block, sorted. Written to a file before and after the
-- fallback (ruling 17) so the two versions can be compared block by block. Read-only. Run from warehouse/.
with role as (
    select accession, role from read_csv('scripts/totals/holdout_2026-11-30.csv', all_varchar = true)
)
, pv as (
    select accession, context_id, case when status in ('normalised', 'corrected') then value end as fv
    from int_field_corrected where field = 'fair_value'
)
, s as (
    select m.accession, m.row_index, sum(case when m.member_kind = 'position' then pv.fv else lb.printed_fair_value end) as s
    from int_block_member m
    left join pv on m.member_kind = 'position' and pv.accession = m.accession and pv.context_id = m.member_context_id
    left join int_block lb on m.member_kind = 'line' and lb.accession = m.accession and lb.row_index = m.member_row_index
    group by 1, 2
)
select b.cik, r.role, b.accession, b.row_index, b.membership_status, b.membership_source, b.members
    , case when b.membership_status = 'determined' then coalesce(s.s, 0) - b.printed_fair_value end as diff
from int_block b
join role r on r.accession = b.accession
left join s on s.accession = b.accession and s.row_index = b.row_index
order by 1, 3, 4
