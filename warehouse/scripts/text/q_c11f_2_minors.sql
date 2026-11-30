-- C11 fix round 1, the review's minors: (a) category status of the old_wrong rows; (b) where the positions whose read lien is other_secured went
-- (lien_position rows by result and cause, and not compared); (c) the non-equal rows on positions read by the after-corrections entry point
select 'old_wrong_status' as part, category_status as k1, null as k2, count(*) n
from cmp_class where cause = 'old_wrong' group by 2
union all
select 'other_secured_lien', coalesce(c.result, '?'), coalesce(c.cause, c.not_compared, '-'), count(*)
from cmp_class c
where c.field = 'lien_position' and c.lien = 'other_secured'
group by 2, 3
union all
select 'corrected_page_non_equal', c.cause, c.field, count(*)
from cmp_class c
join int_class_corrected_page p on p.accession = c.accession and p.context_id = c.context_id and p.field = 'category'
where c.cause is not null
group by 2, 3
order by 1, 2, 3
