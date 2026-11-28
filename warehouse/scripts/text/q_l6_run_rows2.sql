-- Text slice L task L6 part B: the two multi-comma and the one catalog position of unit 780757dd23c39f04 in full: the label core, the forward pattern's issuer and
-- instrument, and the printed issuer and instrument. Read-only.
select m.report_date, f.p_issuer as issuer_f, f.p_instrument_text as instr_f, c.issuer_text as page_issuer, c.instrument_text as page_instrument
from int_text_name_unit_member m
left join int_text_name_proposal_fit f on f.unit_key = m.unit_key and f.core = m.core and f.run_order = 'fwd' and f.run_id = '2026-11-27_labels_run1'
left join int_page_name_cell c on c.accession = m.accession and c.context_id = m.context_id
where m.unit_key = '780757dd23c39f04' and (m.core like 'Pegasus%' or m.core like 'Dundee%')
order by 1;
