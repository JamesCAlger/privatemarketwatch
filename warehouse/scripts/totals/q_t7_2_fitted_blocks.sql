-- T7: the blocks of the FITTED filings (stg_totals_holdout), per filing, level and kinds: how many tie, members, unit.
-- Used to choose seeded cases. Read-only. Run from warehouse/.
select c.cik, c.accession, c.report_date, c.level, array_to_string(list_sort(c.kinds), '+') as kinds, c.status
    , count(*) as blocks, min(c.member_count) as min_members, max(c.member_count) as max_members
    , min(c.printing_unit) as min_unit, max(c.printing_unit) as max_unit, count(distinct c.schedule_seq) as schedules
from int_block_check c
where c.filing_role = 'fitted'
group by all
order by c.cik, c.report_date, c.level, kinds, c.status
