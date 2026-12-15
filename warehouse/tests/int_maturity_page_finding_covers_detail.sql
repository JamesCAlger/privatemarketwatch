-- Slice 6 S1 (2026-12-14): every row of int_maturity_page_differs is in exactly one finding of int_maturity_page_finding
-- (same fund and constraint), and each finding counts exactly its detail positions. Returns one row per problem.
-- Ceiling 0, error.
select 'detail row in no finding or in two' as problem, d.cik, d.constraint_name, d.accession, d.context_id
from {{ ref('int_maturity_page_differs') }} d
left join {{ ref('int_maturity_page_finding') }} f on f.cik = d.cik and f.constraint_name = d.constraint_name
group by d.cik, d.constraint_name, d.accession, d.context_id
having count(f.finding_id) <> 1
union all
select 'finding positions differ from its detail', f.cik, f.constraint_name, null, null
from {{ ref('int_maturity_page_finding') }} f
left join {{ ref('int_maturity_page_differs') }} d on d.cik = f.cik and d.constraint_name = f.constraint_name
group by f.cik, f.constraint_name, f.positions
having count(distinct d.accession || '|' || d.context_id) <> f.positions
