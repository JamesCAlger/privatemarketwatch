-- q_t0_holdout: the fitted/holdout split of filings for the totals slice (task T0).
-- Measurement: holdout list. Fitted = each fund's latest two filings loaded (the two the measurements 1, 2, 5 used).
-- Rule set: none (no block is read; filing-level counts only).
-- Read-only: select only, no write.
-- Source: int_row_corrected (same source as q_t0_1a_filings). Published positions = rows with is_published.
-- Scope funds: the five v0.5 funds (Ares, BCRED, Blue Owl, Apollo, HPS). Filings with no row there are not listed.
with f as (
  select cik, report_date, accession, count(*) filter (where is_published) published_positions, count(*) rows_all
  from int_row_corrected
  where cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
  group by all
), r as (select *, dense_rank() over (partition by cik order by report_date desc) rk from f)
select cik, accession, report_date, case when rk <= 2 then 'fitted' else 'holdout' end as role, published_positions, rows_all
from r order by cik, report_date desc
