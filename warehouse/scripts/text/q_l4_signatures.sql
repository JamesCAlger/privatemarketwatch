-- Text slice L task L4: table signatures of schedule tables that hold published positions, per fund, with the first
-- five leaf headers, the quarter range and the position count. Read-only.
with t as (
    select pp.cik, pp.accession, pp.table_index, count(*) as positions
    from int_page_position pp where pp.is_published and pp.placement_status = 'one_row' group by 1, 2, 3
)
select right(t.cik, 4) as fund, s.table_signature, min(s.report_date) as first_q, max(s.report_date) as last_q
    , count(*) as tables, sum(t.positions) as positions
from t join int_page_schedule s using (accession, table_index)
group by 1, 2 order by 1, positions desc
