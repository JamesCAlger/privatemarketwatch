-- Text slice L task L8 (2026-11-28): the relabels (kind relabel, step label; int_label applies them) against today's page reading. A relabel
-- equals the page where the corrected label starts with the printed issuer (int_page_name_cell.issuer_text, letters and digits, case ignored:
-- the comparison of q_l0_relabels.sql). Counts first (the last column) then, for each relabel that does not, the filed label, the corrected
-- label and the printed cell (issuer text, instrument text, held tail). Read-only.
with r as (
    select a.correction_id, a.accession, a.context_id, a.outcome, a.value_before as label_filed, a.value_after as label_corrected
        , regexp_replace(lower(a.value_after), '[^a-z0-9]', '', 'g') as vn
        , regexp_replace(lower(a.value_before), '[^a-z0-9]', '', 'g') as fn
        , pg.issuer_text, pg.instrument_text, pg.cell_instrument_tail, pg.accession is not null as has_page_row
        , regexp_replace(lower(coalesce(pg.issuer_text, '')), '[^a-z0-9]', '', 'g') as inn
    from int_correction_application a
    left join int_page_name_cell pg on pg.accession = a.accession and pg.context_id = a.context_id
    where a.step = 'label' and a.outcome = 'applied'
)
select 'summary' as kind, count(*)::varchar as correction_id, null as accession, null as context_id
    , count(*) filter (where has_page_row and inn <> '' and starts_with(vn, inn))::varchar as label_filed
    , count(*) filter (where has_page_row and inn <> '' and starts_with(fn, inn))::varchar as label_corrected
    , count(*) filter (where not (has_page_row and inn <> '' and starts_with(vn, inn)))::varchar as issuer_text
    , count(*) filter (where not has_page_row)::varchar as instrument_text, null as cell_instrument_tail
from r
union all
select 'not_equal', correction_id, accession, context_id, label_filed, label_corrected, issuer_text, instrument_text, cell_instrument_tail
from r
where not (has_page_row and inn <> '' and starts_with(vn, inn))
