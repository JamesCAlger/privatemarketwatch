-- Text slice L task L0: the spread field of int_text_rate_read against production's spread, on the rows production holds
-- and this layer's spine leaves empty (cmp_rate outcome new_empty, field spread, both bases: the basis of section 8 of
-- docs/baseline_text_rates_phase3_2026-11-26.md, "spread 792 unread, 189 read, 37 equal, 152 differ"). Run before and
-- after the L0 change with this same file; columns used exist in both states. spread = cash margin before L0, total
-- after. Tolerance 0.005 (as q_t3_unread_now_read.sql). Equal to production is consistency, not correctness.
-- cause of a difference, first that applies:
--   prod_eq_spread_plus_pik_spread  production = spread + the PIK margin read here as pik_spread
--   prod_eq_spread_plus_pik_rate    production = spread + the PIK number read here as pik_rate (open owner question)
--   prod_eq_pik_spread_alone        production = the PIK margin alone
--   not_yet_explained               none of the above
with u as (
    select c.basis, c.cik, c.value_production as p, r.accession is not null as has_read_row
        , r.spread as v, r.pik_spread, r.pik_rate, r.spread_status
    from cmp_rate c
    left join int_text_rate_read r on r.accession = c.accession and r.context_id = c.context_id
    where c.outcome = 'new_empty' and c.field = 'spread'
)
select basis, cik
    , count(*) as unread
    , count(*) filter (where v is not null) as now_read
    , count(*) filter (where v is not null and abs(v - p) <= 0.005) as equal_production
    , count(*) filter (where v is not null and abs(v - p) > 0.005) as differ_production
    , count(*) filter (where v is not null and abs(v - p) > 0.005 and pik_spread is not null
                       and abs(v + pik_spread - p) <= 0.005) as prod_eq_spread_plus_pik_spread
    , count(*) filter (where v is not null and abs(v - p) > 0.005 and pik_spread is null and pik_rate is not null
                       and abs(v + pik_rate - p) <= 0.005) as prod_eq_spread_plus_pik_rate
    , count(*) filter (where v is not null and abs(v - p) > 0.005 and pik_spread is not null
                       and abs(pik_spread - p) <= 0.005) as prod_eq_pik_spread_alone
    , count(*) filter (where v is not null and abs(v - p) > 0.005
                       and not (pik_spread is not null and (abs(v + pik_spread - p) <= 0.005 or abs(pik_spread - p) <= 0.005))
                       and not (pik_spread is null and pik_rate is not null and abs(v + pik_rate - p) <= 0.005)) as not_yet_explained
    , count(*) filter (where v is null and has_read_row) as read_row_no_spread
    , count(*) filter (where not has_read_row) as no_ruled_cell
from u
group by all
order by 1, 2
