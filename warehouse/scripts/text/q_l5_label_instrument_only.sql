-- Text slice L task L5: instrument values that come from the label only (the page has none), per fund, and how many sit on a
-- page cell that holds the rule's separator (the L4 concern: an instrument printed in the cell that the page read does not
-- take, 77 rows at L4). Read-only (the separator flag is read here, not in the model).
select right(r.cik, 4) as fund, count(*) as label_only_instrument
    , count(*) filter (where p.cell_has_separator) as on_cell_with_separator
    , count(*) filter (where p.issuer_text is null) as no_page_issuer
from int_text_name_read r
left join int_page_name_cell p on p.accession = r.accession and p.context_id = r.context_id
where r.part = 'instrument_text' and r.status = 'label_only' and r.is_published
group by 1 order by 1
