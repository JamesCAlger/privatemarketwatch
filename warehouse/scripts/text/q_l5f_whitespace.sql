-- Text slice L task L5 fix round 1 item 8: published name values changed by the white-space collapse (runs of two or more white-space
-- characters, a tab or a line break made one space). Label side: the label part text as cut; page side: the raw issuer cell text of the
-- position's issuer row (int_page_cell_column) before L4's collapse. Read-only.
select 'label parts of issuer/instrument (published positions)' as what, count(*) as n
from int_label_part p join int_page_name_cell c on c.accession = p.accession and c.context_id = p.context_id
where p.part in ('issuer', 'instrument_text') and regexp_matches(p.text, '\s\s|[\t\r\n]')
union all
select 'page issuer cells (raw text of the issuer row and column)', count(*)
from int_page_name_cell n
join int_page_name_rule r on r.rule_id = n.rule_id
join int_page_cell_column cc on cc.accession = n.accession and cc.row_index = n.issuer_row and cc.header_signature = r.issuer_column
where n.issuer_text is not null and cc.shape <> 'footnote_mark' and regexp_matches(cc.text, '\s\s|[\t\r\n]')
