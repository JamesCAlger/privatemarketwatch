-- C4: positions published after corrections with no category, with the name read's instrument text and source, and the label part
select p.cik, p.accession, p.context_id, p.report_date, p.read_by, p.is_cash, n.value as instrument_text, n.source as instrument_source
  , lp.text as label_instrument, r.label_value, r.label_rule_id
from int_text_class_position p
left join int_text_name_read n on n.accession = p.accession and n.context_id = p.context_id and n.part = 'instrument_text'
left join int_label_part lp on lp.accession = p.accession and lp.context_id = p.context_id and lp.part = 'instrument_text'
left join int_text_class_read r on r.accession = p.accession and r.context_id = p.context_id and r.field = 'category'
where p.category is null order by 1, 4
