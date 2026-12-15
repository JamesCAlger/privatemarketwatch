-- Slice 6 close (2026-12-15), R4 page read: how the principal of the R4 candidates relates to cost and fair value, by report year.
-- A par of a subordinated note: cost and fair value are a fraction of it and vary. A unit count at one dollar: cost near principal.
with cand as (
    select distinct accession, context_id from main.int_class_value_candidate where rule = 'R4'
)
, v as (
    select o.accession, o.context_id, o.report_date
        , max(case when o.field = 'principal_amount' then try_cast(o.value as double) end) as principal
        , max(case when o.field = 'cost' then try_cast(o.value as double) end) as cost
        , max(case when o.field = 'fair_value' then try_cast(o.value as double) end) as fair_value
        , max(case when o.field = 'shares' then try_cast(o.value as double) end) as shares
        , max(case when o.field = 'maturity_date' then o.value end) as maturity
    from main.int_observation_field o join cand using (accession, context_id)
    group by all
)
select year(report_date) as yr, count(*) as positions
     , count(*) filter (where abs(cost - principal) <= 0.01 * principal) as cost_within_1pct_of_principal
     , count(*) filter (where cost < 0.95 * principal) as cost_below_95pct
     , count(*) filter (where cost > 1.05 * principal) as cost_above_105pct
     , round(median(cost / nullif(principal, 0)), 3) as median_cost_to_principal
     , round(median(fair_value / nullif(principal, 0)), 3) as median_fv_to_principal
     , count(shares) as with_shares, count(maturity) as with_maturity
     , count(*) filter (where principal = round(principal, -3)) as principal_round_thousand
from v group by 1 order by 1
