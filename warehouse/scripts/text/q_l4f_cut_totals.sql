-- Text slice L task L4 fix round 1: cut positions per fund now, those the first version also cut (the label core, white space collapsed,
-- equals head - tail), and the newly cut (q_l4f_newly_cut.sql lists them). Read-only.
select right(n.cik, 4) as fund, count(*) as cut_now
    , count(*) filter (where regexp_replace(trim(r.core), '\s+', ' ', 'g') = n.issuer_text || ' - ' || n.instrument_text) as cut_before_too
    , count(*) filter (where regexp_replace(trim(r.core), '\s+', ' ', 'g') <> n.issuer_text || ' - ' || n.instrument_text) as newly_cut
from int_page_name_cell n join int_label_read r using (accession, context_id)
where n.instrument_cut = 'cut' group by 1 order by 1
