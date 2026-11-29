-- Text slice L task L0 fix round 1: every pik_rate cell read on a position that also reads a reference rate and a
-- cash margin (spread_cash), by fund and printed shape, with where "incl" sits. Read-only.
with p as (
    select accession, context_id from int_text_rate_read
    where reference_rate is not null and spread_cash is not null
)
select c.cik, c.shape, c.column_holds, count(distinct (c.accession, c.context_id)) as positions
    , count(*) filter (where c.whole_coupon) as whole_coupon_cells
    , count(distinct (c.accession, c.context_id)) filter (where r.pik_spread is not null) as has_pik_spread
    , min(c.cell_text) as example
from int_text_rate_read_cell c
join p using (accession, context_id)
join int_text_rate_read r using (accession, context_id)
where c.field = 'pik_rate' and c.status = 'read'
group by all order by 1, 4 desc
