-- T11: block members of determined blocks against production's rows through cmp_row_set (accession, context_id), by
-- member kind and match. Also cmp_excluded_quarter. Read-only.
with det as (select accession, row_index, cik, report_date from int_block_check where membership_status = 'determined')
, m as (
    select m.*, d.cik as bcik
        , c.side, c.fair_value as prod_fv, c.basis
        , exists (select 1 from cmp_excluded_quarter e where e.cik = d.cik and e.report_date = d.report_date) as excluded
    from int_block_member m
    join det d on d.accession = m.accession and d.row_index = m.row_index
    left join cmp_row_set c on c.accession = m.accession and c.context_id = m.member_context_id and c.side <> 'new_only'
)
select bcik, member_kind, excluded, side, count(*) as members, count(prod_fv) as with_prod_fv
from m group by all order by all
