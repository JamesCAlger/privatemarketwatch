-- Slice 6 S4 (2026-12-14): the unresolved values per reason, kind and fund (int_unresolved_reason): values, distinct positions,
-- positions and fair value (USD m) on the fund's own latest report date (the latest date with a published position; a position
-- counted once per reason), and whether the reason is in the ledger. A fair value is a sort key, not a measure of error. Read-only.
with last as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
), pos as (
    select rank, reason_id, kind, in_ledger, cik, accession, context_id
         , any_value(report_date) as report_date, any_value(fair_value) as fair_value, count(*) as n_values
    from main.int_unresolved_reason group by all
)
select p.rank, p.reason_id, p.kind, p.in_ledger, p.cik
     , sum(p.n_values) as n_values
     , count(*) as positions
     , count(*) filter (where p.report_date = l.last_date) as latest_positions
     , round(coalesce(sum(p.fair_value) filter (where p.report_date = l.last_date), 0) / 1e6, 1) as fv_latest_musd
from pos p
join last l on l.cik = p.cik
group by all
order by 1, 5
