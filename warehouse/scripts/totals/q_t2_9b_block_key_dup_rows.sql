-- Task T2 fix round 1: the rows of the (accession, block_key) groups found by q_t2_9_block_key_dup.sql, with the
-- context's raw label, other axes and members, fair value and scope. Read-only.
with d as (
    select accession, block_key from int_aggregate where twin_of is null group by 1, 2 having count(*) > 1
)
select a.cik, a.report_date, a.accession, a.context_id, a.role_rule, a.label_text, a.fair_value
    , array_to_string(cf.other_axes, ',') as other_axes, array_to_string(cf.other_members, ',') as other_members
    , s.scope, s.is_cash
from int_aggregate a
join d on d.accession = a.accession and d.block_key = a.block_key
join int_context_feature cf on cf.accession = a.accession and cf.context_id = a.context_id
join int_source_row s on s.accession = a.accession and s.context_id = a.context_id
order by a.accession, a.block_key, a.context_id
