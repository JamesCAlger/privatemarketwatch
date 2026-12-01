-- Totals slice T7 (2026-11-30). Error, ceiling 0: a seeded case is written on a FITTED filing only (the holdout record
-- stg_totals_holdout); a filing of role seen or holdout must not be used to write cases. A filing not in the record
-- (the CI fixture's invented filing) is allowed. One row per case id is the generic unique test on
-- stg_totals_seeded_error.case_id (the branch that repeated it here was dropped in the T12 sweep).
select s.case_id, s.accession, h.filing_role as problem
from {{ ref('stg_totals_seeded_error') }} s
join {{ ref('stg_totals_holdout') }} h on h.accession = s.accession
where h.filing_role <> 'fitted'
