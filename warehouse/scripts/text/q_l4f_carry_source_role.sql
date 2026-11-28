-- Text slice L task L4 fix round 1 (item 7): of the carried issuers, how many come from a row that is NOT the printed row of any position
-- (int_page_position, any role position context, published or not): a row with tagged facts that is a subtotal, a total or another
-- aggregate. Read-only.
select right(n.cik, 4) as fund, count(*) as carried
    , count(*) filter (where not exists (select 1 from int_page_position p where p.accession = n.accession and p.row_index = n.issuer_row)) as source_not_a_position_row
    , min(n.issuer_text) filter (where not exists (select 1 from int_page_position p where p.accession = n.accession and p.row_index = n.issuer_row)) as example
from int_page_name_cell n where n.issuer_origin = 'carried' group by 1 order by 1
