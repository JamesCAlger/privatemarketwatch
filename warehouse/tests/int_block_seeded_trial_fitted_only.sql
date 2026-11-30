-- Totals slice T7 (2026-11-30). Error, ceiling 0: a seeded case is written on a FITTED filing only (the holdout record
-- stg_totals_holdout); a filing of role seen or holdout must not be used to write cases. A filing not in the record
-- (the CI fixture's invented filing) is allowed. Also: one row per case id.
select s.case_id, s.accession, h.filing_role as problem
from {{ ref('stg_totals_seeded_error') }} s
join {{ ref('stg_totals_holdout') }} h on h.accession = s.accession
where h.filing_role <> 'fitted'
union all
select case_id, any_value(accession), 'case id repeated'
from {{ ref('stg_totals_seeded_error') }}
group by case_id
having count(*) > 1
