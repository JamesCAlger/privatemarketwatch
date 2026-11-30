-- C4 owner list docs/c4_class_label_differs.csv (scripts/text/l8_export_list.py): label_differs and label_contradicts_page held rows
-- grouped by fund, constraint, field, the page text that gave the published value (heading or cell) and the label's instrument text. The
-- page value stands; the label's is held. A label value that is the parent or a child of the page value is not listed, nor (fix round
-- 1, ruling 19) one equal to the page source that lost a differ. label_contradicts_page: the page states no value for the field and the
-- label's category contradicts the page (ruling 16 guard). positions over all quarters, first and last quarter, one example with its
-- issuer. A difference between two texts the same filer typed; neither is shown wrong by it.
select h.cik, f.fund_name, h.constraint_name, h.field, h.source as page_source, rp.text_printed as page_text, h.value as page_value
    , rl.text_printed as label_text, h.held_value as label_value
    , count(*) as positions, min(h.report_date) as first_quarter, max(h.report_date) as last_quarter
    , min(h.accession || '|' || h.context_id) as example
    , min_by(i.value, h.accession || '|' || h.context_id) as example_issuer
    , 'The label names a different instrument from the printed page; the page is published. Is the label stale, or the page row?' as question
from int_text_class_held h
left join int_class_text_rule rp on rp.rule_id = h.rule_id
left join int_class_text_rule rl on rl.rule_id = h.held_rule_id
left join dim_fund f on f.cik = h.cik
left join int_text_name_read i on i.accession = h.accession and i.context_id = h.context_id and i.part = 'issuer'
where h.constraint_name in ('label_differs', 'label_contradicts_page')
group by h.cik, f.fund_name, h.constraint_name, h.field, h.source, rp.text_printed, h.value, rl.text_printed, h.held_value
order by positions desc, h.cik, h.field, page_text, label_text
