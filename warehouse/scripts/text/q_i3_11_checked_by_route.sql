-- Slice I task I3 fix round 1: published positions graded checked per fund and route (checked_by), with whether the route's name
-- test is independent of the heading read. label: every label-named block is opened by general:label_match at the heading whose
-- key equals the label key, so the label agrees with the heading by construction. member_rule: the I1 industry_member rules were
-- written by pairing each member with the nearest industry-level heading above the total (q_i1_2), so the rule agrees with the
-- heading by construction. member_string: the only route where the name tests the heading read. On the first two, checked rests
-- on the tie alone. Part 'hps_unlabelled': HPS's unlabelled industry blocks to 2025-12-31 by filing role and named_by.
select 'checked' as part, cik, checked_by as route
    , case when checked_by = 'member_string' then 'yes' else 'no' end as name_independent_of_heading
    , count(*) as n
from int_industry_read
where grade = 'checked'
group by all
union all
select 'hps_unlabelled', b.filing_role, coalesce(b.named_by, '(' || b.check_status || ')')
    , case when b.named_by = 'member_string' then 'yes' when b.named_by is null then '' else 'no' end
    , count(*)
from int_industry_block b
join int_block_check c on c.accession = b.accession and c.row_index = b.row_index
where b.cik = '0001838126' and c.label_kind = 'none' and b.report_date <= date '2025-12-31'
group by all
union all
select 'label_blocks_opened_by', cik, membership_source, '', count(*)
from int_industry_block
where named_by = 'label'
group by all
order by 1, 2, 3
