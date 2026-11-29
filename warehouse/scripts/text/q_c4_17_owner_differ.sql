-- C4 owner list docs/c4_class_differ.csv (written by scripts/text/l8_export_list.py): the read rows with status differ (heading and cell
-- state different values outside one family), grouped by fund, field, heading text and cell text. published / held: the value published
-- (category and lien: the heading's; type: the cell's) and the value held. positions over all quarters, first and last quarter, one example.
-- A difference between two texts the same filer typed; neither is shown wrong by it.
select r.cik, r.field, rh.text_printed as heading_text, rc.text_printed as cell_text
    , r.value as published, r.source as published_from, r.other_value as held
    , count(*) as positions, min(r.report_date) as first_quarter, max(r.report_date) as last_quarter
    , min(r.accession || '|' || r.context_id) as example
from int_text_class_read r
left join int_class_text_rule rh on rh.rule_id = r.heading_rule_id
left join int_class_text_rule rc on rc.rule_id = r.cell_rule_id
where r.status = 'differ'
group by all
order by positions desc, r.cik, r.field, heading_text, cell_text
