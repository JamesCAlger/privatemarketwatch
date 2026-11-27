-- Text slice L task L0 fix round 1: the rows where the read spread differs from production (cmp_rate new_empty,
-- spread), by fund, printed margin text shape and statuses. Read-only.
select c.cik, r.spread_status, r.pik_spread_status
    , (select min(x.shape) from int_text_rate_read_cell x where x.accession = r.accession and x.context_id = r.context_id and x.field in ('pik_rate','pik_spread','spread_cash') and x.status = 'read') as shape
    , count(*) as n, min(c.value_production) as prod_min, min(r.spread) as spread_min
    , min(r.spread_cash) as cash_min, min(r.pik_spread) as pik_min
    , (select min(x.cell_text) from int_text_rate_read_cell x where x.accession = r.accession and x.context_id = r.context_id and x.field in ('pik_rate','pik_spread','spread_cash') and x.status = 'read') as example
from cmp_rate c join int_text_rate_read r on r.accession = c.accession and r.context_id = c.context_id
where c.outcome = 'new_empty' and c.field = 'spread' and r.spread is not null and abs(r.spread - c.value_production) > 0.005
group by all order by 1, 5 desc
