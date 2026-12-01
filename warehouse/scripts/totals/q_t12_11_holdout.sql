-- Totals slice T12, final counts: filings per fund and role in the holdout record (stg_totals_holdout, read from
-- scripts/totals/holdout_2026-11-30.csv). Read-only. Run from warehouse/.
select cik, filing_role, count(*) as filings
from main.stg_totals_holdout
group by all
union all
select '(all)', filing_role, count(*) from main.stg_totals_holdout group by all
order by 1, 2
