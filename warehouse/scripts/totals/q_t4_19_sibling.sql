-- T4: baseline_int_position_heading_sibling_sections per fund after T4 (stored test failures of the full build).
select s.cik, count(*) as positions
from main_dbt_test__audit.baseline_int_position_heading_sibling_sections t
join (select distinct accession, cik from int_page_schedule) s on s.accession = t.accession
group by 1 order by 1
