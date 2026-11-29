-- Text slice L task L5 fix round 1 item 2: `checked` is not circular. Per fund and part: rows graded checked, and of the compared rows on a
-- page cut (the page instrument or issuer comes from a cut of the cell, cut_refusal null and a separator in the cell) how many agree and how
-- many differ. Cut rows that differ from the label show the page cut does not copy the label. Read-only.
select right(r.cik, 4) as fund, r.part
    , count(*) filter (where r.grade = 'checked') as checked
    , count(*) filter (where c.instrument_cut = 'cut' and r.status in ('agree', 'differ')) as cut_rows_compared
    , count(*) filter (where c.instrument_cut = 'cut' and r.status = 'agree') as cut_rows_agree
    , count(*) filter (where c.instrument_cut = 'cut' and r.status = 'differ') as cut_rows_differ
from int_text_name_read r
join int_page_name_cell c on c.accession = r.accession and c.context_id = r.context_id
where r.part in ('issuer', 'instrument_text') and r.is_published
group by 1, 2 order by 2, 1
