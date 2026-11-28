-- Text slice L task L4: the page reading per fund (all published positions, all quarters): origin or reason of the issuer,
-- instrument filled, instrument cut status. Read-only.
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
    , count(*) filter (where instrument_cut = 'guard_refused') as guard_refused
    , count(*) filter (where instrument_cut = 'label_differs') as label_differs
    , count(*) filter (where instrument_cut = 'label_differs' and cell_has_separator) as differs_with_sep
    , count(*) filter (where instrument_cut = 'separator_not_cut') as sep_not_cut
from int_page_name_cell group by 1 order by 1
