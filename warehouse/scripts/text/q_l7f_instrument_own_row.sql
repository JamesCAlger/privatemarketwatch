-- Text slice L task L7 fix round 1, item 7: N3 for the instrument. A position whose instrument text was read (origin column or cut) must find that text in
-- a cell of the position's OWN printed row (int_page_cell_column, same accession and row_index). Counted per fund: instruments read, found, not found.
-- Read-only. Same test as the macro page_name_carry_problems problem 'instrument text not in the position row'.
select right(n.cik, 4) as fund, count(*) as instruments_read
    , count(*) filter (where exists (select 1 from int_page_cell_column cc where cc.accession = n.accession and cc.row_index = n.row_index
                                     and contains(cc.text, n.instrument_text))) as found_in_own_row
    , count(*) filter (where not exists (select 1 from int_page_cell_column cc where cc.accession = n.accession and cc.row_index = n.row_index
                                     and contains(cc.text, n.instrument_text))) as not_found
from int_page_name_cell n
where n.instrument_origin is not null
group by 1 order by 1;
