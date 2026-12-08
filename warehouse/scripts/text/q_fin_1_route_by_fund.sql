-- Slice I final fix wave (F1, 2026-12-08): after the route order became member_string, label, member_rule. Per fund:
--   part 'checked'         published positions graded checked, by checked_by (int_industry_read); the per-fund checked total must
--                          equal the I3 figures (Ares 21,022, BCRED 13,516, Blue Owl 8,223, Apollo 4,357, HPS 8,158): the grade
--                          did not change
--   part 'named_same'      tied blocks of check_status named_same by named_by, with their published positions
--   part 'both_name'       named_same blocks where BOTH the label and the member (by string) name the industry: the blocks the old
--                          order recorded as label
--   part 'label_member_differ'  blocks with label_member_differ true, by check_status
-- A route is the evidence of the name test, not proof of the industry: member_string is a string test between two things the
-- same filer wrote.
select 'checked' as part, cik, checked_by as route, count(*) as n, null::bigint as positions
from int_industry_read
where grade = 'checked'
group by all
union all
select 'checked_total', cik, '', count(*), null from int_industry_read where grade = 'checked' group by all
union all
select 'named_same', cik, named_by, count(*), sum(positions_published)
from int_industry_block
where check_status = 'named_same'
group by all
union all
select 'both_name', cik, named_by, count(*), sum(positions_published)
from int_industry_block
where check_status = 'named_same' and label_names_industry and named_by = 'member_string'
group by all
union all
select 'label_member_differ', cik, check_status || ':' || coalesce(named_by, ''), count(*), sum(positions_published)
from int_industry_block
where label_member_differ
group by all
order by 1, 2, 3
