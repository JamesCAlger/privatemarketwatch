-- Text slice L task L4 (fix round 1 columns): the page reading per fund (all published positions, all quarters): origin or reason of the
-- issuer, instrument filled, and the cut: cut, refused (by reason), no separator, and refused cells with the held tail. Read-only.
select right(cik, 4) as fund, count(*) as positions
    , count(*) filter (where issuer_origin = 'own') as own
    , count(*) filter (where issuer_origin = 'carried') as carried
    , count(*) filter (where issuer_text is null) as no_issuer
    , count(*) filter (where issuer_reason = 'no_printed_row') as r_no_printed_row
    , count(*) filter (where issuer_reason = 'no_header') as r_no_header
    , count(*) filter (where issuer_reason = 'no_rule') as r_no_rule
    , count(*) filter (where issuer_reason = 'no_issuer_cell') as r_no_issuer_cell
    , count(*) filter (where issuer_reason = 'carry_from_heading') as r_carry_from_heading
    , count(*) filter (where instrument_text is not null) as instrument
    , count(*) filter (where instrument_origin = 'cut') as instr_cut
    , count(*) filter (where instrument_cut = 'refused') as refused
    , count(*) filter (where cut_refusal = 'no_instrument_word') as ref_no_word
    , count(*) filter (where cut_refusal = 'tail_is_name') as ref_tail_is_name
    , count(*) filter (where cut_refusal = 'empty_part') as ref_empty_part
    , count(*) filter (where cut_refusal is not null and cell_instrument_tail is not null) as refused_with_tail
    , count(*) filter (where instrument_cut = 'no_separator') as no_separator
from int_page_name_cell group by 1 order by 1
