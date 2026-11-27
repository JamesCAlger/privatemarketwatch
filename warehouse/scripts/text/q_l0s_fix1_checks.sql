-- Text slice L task L0 fix round 1: (a) the baseline_int_text_rate_constraint_dropped rows by fund, field, status and
-- printed text; (b) the rows of tests/int_text_rate_spread_fields.sql. Read-only.
select 'dropped' as what, cik, field, status, count(*) as n, min(cell_text) as example
from (
    select r.cik, 'pik_spread' as field, r.pik_spread_status as status
        , (select min(c.cell_text) from int_text_rate_read_cell c where c.accession = r.accession and c.context_id = r.context_id and c.field in ('pik_rate', 'pik_spread') and c.status = 'read') as cell_text
    from int_text_rate_read r where r.pik_spread_status like 'constraint%'
    union all
    select r.cik, 'spread_cash', r.spread_cash_status
        , (select min(c.cell_text) from int_text_rate_read_cell c where c.accession = r.accession and c.context_id = r.context_id and c.field = 'spread_cash' and c.status = 'read')
    from int_text_rate_read r where r.spread_cash_status like 'constraint%'
) group by all order by 2, 3, 4;
