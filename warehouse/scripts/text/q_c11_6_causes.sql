-- C11: the cause table, per fund, field and cause (counts sum to the non-equal rows: differ, empty_here, empty_in_production), and the
-- rows where more than one test holds (tests_matched with a comma)
select cik, field, cause, count(*) n, count(*) filter (where contains(tests_matched, ',')) n_overlap
from cmp_class
where cause is not null
group by all
order by cik, field, n desc
