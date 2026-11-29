-- C4 owner list docs/c4_class_label_differs.csv (scripts/text/l8_export_list.py): label_differs held rows grouped by fund, field, the page
-- text that gave the published value (heading or cell) and the label's instrument text. The page value stands; the label's is held. A
-- label value that is the parent or a child of the page value is not listed. positions over all quarters, first and last quarter, one
-- example. A difference between two texts the same filer typed; neither is shown wrong by it.
select h.cik, h.field, h.source as page_source, rp.text_printed as page_text, h.value as page_value
    , rl.text_printed as label_text, h.held_value as label_value
    , count(*) as positions, min(h.report_date) as first_quarter, max(h.report_date) as last_quarter
    , min(h.accession || '|' || h.context_id) as example
from int_text_class_held h
left join int_class_text_rule rp on rp.rule_id = h.rule_id
left join int_class_text_rule rl on rl.rule_id = h.held_rule_id
where h.constraint_name = 'label_differs'
group by all
order by positions desc, h.cik, h.field, page_text, label_text
