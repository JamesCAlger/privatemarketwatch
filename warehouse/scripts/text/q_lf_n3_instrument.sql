-- Text slice L final fix wave (2026-11-28, ruling 29b): N3's instrument check by origin. A column instrument is found when it EQUALS a cell of
-- the position's own row (after trimming); a cut instrument when it is CONTAINED in one (true by construction). found_sub is the old test.
select n.cik, n.instrument_origin, count(*) n,
 count(*) filter (where exists (select 1 from int_page_cell_column cc where cc.accession=n.accession and cc.row_index=n.row_index and contains(cc.text, n.instrument_text))) as found_sub,
 count(*) filter (where exists (select 1 from int_page_cell_column cc where cc.accession=n.accession and cc.row_index=n.row_index and trim(cc.text) = trim(n.instrument_text))) as found_eq
from int_page_name_cell n where n.instrument_origin is not null group by all order by 1,2
