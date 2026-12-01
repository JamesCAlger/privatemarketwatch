-- T11: positions this layer has and production does not (cmp_row_set side new_only), per fund, basis and cause, and
-- whether each is a member of a determined block, of any block, or of none. Read-only.
with mem as (
    select m.accession, m.member_context_id, bool_or(c.membership_status = 'determined') as in_determined
    from int_block_member m join int_block_check c on c.accession = m.accession and c.row_index = m.row_index
    group by 1, 2
)
select r.cik, r.basis, r.cause, r.cause_detail
    , count(*) as rows_
    , count(*) filter (where m.in_determined) as in_determined_block
    , count(*) filter (where m.member_context_id is not null and not m.in_determined) as in_other_block
    , count(*) filter (where m.member_context_id is null) as in_no_block
    , round(sum(r.new_fair_value) / 1e6, 3) as new_fv_musd
    , count(*) filter (where r.report_date = '2026-03-31') as at_2026_03_31
from cmp_row_set r
left join mem m on m.accession = r.accession and m.member_context_id = r.context_id
where r.side = 'new_only'
group by all order by all
