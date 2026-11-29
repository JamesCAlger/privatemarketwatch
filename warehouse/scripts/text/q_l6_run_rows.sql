-- Text slice L task L6 part B: for each unit of run 2026-11-27_labels_run1 that was rejected, each distinct core with the forward and reversed
-- pattern's issuer and instrument cut, and the printed issuer and instrument of the unit's positions (the page; read here for the records only).
-- fits_f / fits_r: the pattern fits the core; rebuilds_f / rebuilds_r. Read-only.
select m.unit_key[1:6] as unit, substr(m.core, 1, 70) as core
    , f.fits as fits_f, f.rebuilds as rebuilds_f, substr(f.p_issuer, 1, 40) as issuer_f, substr(f.p_instrument_text, 1, 30) as instr_f
    , r.fits as fits_r, substr(r.p_issuer, 1, 40) as issuer_r
    , substr(any_value(c.issuer_text), 1, 45) as page_issuer, substr(any_value(c.instrument_text), 1, 30) as page_instrument, count(*) as positions
from int_text_name_unit_member m
left join int_text_name_proposal_fit f on f.unit_key = m.unit_key and f.core = m.core and f.run_order = 'fwd' and f.run_id = '2026-11-27_labels_run1'
left join int_text_name_proposal_fit r on r.unit_key = m.unit_key and r.core = m.core and r.run_order = 'rev' and r.run_id = '2026-11-27_labels_run1'
left join int_page_name_cell c on c.accession = m.accession and c.context_id = m.context_id
where m.unit_key in ('00fecd97903c3835', '3ea6f7e78c2303aa', '743aae0e5c584c1a', '780757dd23c39f04', 'e8d14d3747e63917')
group by m.unit_key, m.core, f.fits, f.rebuilds, f.p_issuer, f.p_instrument_text, r.fits, r.p_issuer
order by m.unit_key, m.core;
