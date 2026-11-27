-- Text slice L task L0: the spread field of int_text_rate_read against production's spread, on the rows production holds
-- and this layer's spine leaves empty (cmp_rate outcome new_empty, field spread, both bases: the basis of section 8 of
-- docs/baseline_text_rates_phase3_2026-11-26.md, "spread 792 unread, 189 read, 37 equal, 152 differ"). Run before and
-- after the L0 change with this same file; columns used exist in both states. spread = cash margin before L0, total
-- after. Tolerance 0.005 (as q_t3_unread_now_read.sql). Equal to production is consistency, not correctness.
-- Cause of a difference (one column each; every differing row falls in exactly one of the first four or in the last):
--   prod_eq_spread_plus_pik_spread  production = spread + the PIK margin read here as pik_spread (before L0 only)
--   prod_eq_spread_plus_pik_rate    production = spread + the PIK number read here as pik_rate, no pik_spread (before L0)
--   prod_eq_pik_spread_alone        production = the PIK margin alone
--   prod_eq_spread_cash_only        both margins read here and production = the cash margin alone (no PIK margin added)
--   not_yet_explained               none of the above
with u as (
    select c.basis, c.cik, c.value_production as p, r.accession is not null as has_read_row
        , r.spread as v, r.pik_spread, r.pik_rate, r.spread - r.pik_spread as v_cash
    from cmp_rate c
    left join int_text_rate_read r on r.accession = c.accession and r.context_id = c.context_id
    where c.outcome = 'new_empty' and c.field = 'spread'
)
, d as (
    select *, v is not null and abs(v - p) > 0.005 as differs
        , v is not null and abs(v - p) > 0.005 and pik_spread is not null and abs(v + pik_spread - p) <= 0.005 as c1
        , v is not null and abs(v - p) > 0.005 and pik_spread is null and pik_rate is not null
            and abs(v + pik_rate - p) <= 0.005 as c2
        , v is not null and abs(v - p) > 0.005 and pik_spread is not null and abs(pik_spread - p) <= 0.005 as c3
        , v is not null and abs(v - p) > 0.005 and pik_spread is not null and abs(v_cash - p) <= 0.005 as c4
    from u
)
select basis, cik
    , count(*) as unread
    , count(*) filter (where v is not null) as now_read
    , count(*) filter (where v is not null and not differs) as equal_production
    , count(*) filter (where differs) as differ_production
    , count(*) filter (where c1) as prod_eq_spread_plus_pik_spread
    , count(*) filter (where c2) as prod_eq_spread_plus_pik_rate
    , count(*) filter (where c3 and not c4) as prod_eq_pik_spread_alone
    , count(*) filter (where c4) as prod_eq_spread_cash_only
    , count(*) filter (where differs and not c1 and not c2 and not c3 and not c4) as not_yet_explained
    , count(*) filter (where v is null and has_read_row) as read_row_no_spread
    , count(*) filter (where not has_read_row) as no_ruled_cell
from d
group by all
order by 1, 2
