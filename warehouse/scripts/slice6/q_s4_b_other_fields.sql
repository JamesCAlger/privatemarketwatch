-- Slice 6 S4 design, part B: the unresolved values of int_observation_field outside the rate fields (industry,
-- maturity, non-accrual, dollar principal and its FX rate), per field, status, reason and fund, with latest-date
-- positions, fair value and one example (latest). Read-only.
with u as (
    select f.accession, f.context_id, f.cik, f.report_date, f.field, f.status, f.reason
    from main.int_observation_field f
    where f.status_class = 'unresolved'
      and f.field not in ('interest_rate', 'interest_rate_cash', 'interest_rate_kind', 'spread')
), last as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
)
select u.field, u.status, coalesce(u.reason, '-') as reason, u.cik, count(*) as n_values
     , count(*) filter (where u.report_date = l.last_date) as latest_values
     , round(sum(o.fair_value) filter (where u.report_date = l.last_date) / 1e6, 1) as fv_latest_musd
     , arg_max(u.report_date || ' | ' || o.issuer || ' | ' || coalesce(o.instrument_text, '') || ' | fv '
               || round(o.fair_value / 1e6, 2) || 'm | ccy ' || coalesce(o.principal_amount_currency, '-'),
               u.report_date || u.context_id) as example
from u
join last l on l.cik = u.cik
join main.int_observation o using (accession, context_id)
group by all
order by 1, 2, 3, 4
