-- L11 part B: placement and page read of the positions a correction made published (int_name_corrected_page_cell), per fund.
select right(cik, 4) as cik, placement_status, placement_basis, issuer_origin, issuer_reason, instrument_origin
    , count(*) as positions, count(issuer_text) as with_issuer, count(instrument_text) as with_instrument
from int_name_corrected_page_cell
group by all order by 1, 2, 3, 4
