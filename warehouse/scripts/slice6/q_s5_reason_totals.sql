-- Slice 6 S4 (2026-12-14): per reason over the five funds: values, distinct positions, positions and fair value (USD m) on each
-- fund's own latest date (a position counted once per reason), the fields it holds. Read-only.
with last as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
), pos as (
    select reason_id, accession, context_id, any_value(cik) as cik, any_value(report_date) as report_date
         , any_value(fair_value) as fair_value, count(*) as n_values
    from main.int_unresolved_reason group by all
)
select s.rank, s.reason_id, s.kind, s.in_ledger
     , coalesce(sum(p.n_values), 0) as n_values
     , count(p.accession) as positions
     , count(p.accession) filter (where p.report_date = l.last_date) as latest_positions
     , round(coalesce(sum(p.fair_value) filter (where p.report_date = l.last_date), 0) / 1e6, 1) as fv_latest_musd
     , (select string_agg(distinct field, ';' order by field) from main.int_unresolved_reason r where r.reason_id = s.reason_id) as fields
from main.unresolved_reason s
left join pos p on p.reason_id = s.reason_id
left join last l on l.cik = p.cik
group by all
order by 1
