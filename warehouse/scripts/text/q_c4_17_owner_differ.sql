-- C4 owner list docs/c4_class_differ.csv (written by scripts/text/l8_export_list.py): the read rows with status differ (heading and cell
-- state different values outside one family), grouped by fund, field, heading text and cell text. published / held: the value published
-- (category and lien: the heading's; type: the cell's) and the value held. positions over all quarters, first and last quarter, one
-- example with its issuer. Fix round 1 (review M7): fund name, the example's issuer, and the question for the owner.
-- A difference between two texts the same filer typed; neither is shown wrong by it.
with d as (
    select r.*, rh.text_printed as heading_text, rc.text_printed as cell_text
    from int_text_class_read r
    left join int_class_text_rule rh on rh.rule_id = r.heading_rule_id
    left join int_class_text_rule rc on rc.rule_id = r.cell_rule_id
    where r.status = 'differ'
)

select d.cik, f.fund_name, d.field, d.heading_text, d.cell_text
    , d.value as published, d.source as published_from, d.other_value as held
    , count(*) as positions, min(d.report_date) as first_quarter, max(d.report_date) as last_quarter
    , min(d.accession || '|' || d.context_id) as example
    , min_by(i.value, d.accession || '|' || d.context_id) as example_issuer
    , 'Heading and cell disagree. Is the published value (heading for category and lien, cell for type) right for these positions, or should the vocabulary change?' as question
from d
left join dim_fund f on f.cik = d.cik
left join int_text_name_read i on i.accession = d.accession and i.context_id = d.context_id and i.part = 'issuer'
group by d.cik, f.fund_name, d.field, d.heading_text, d.cell_text, d.value, d.source, d.other_value
order by positions desc, d.cik, d.field, d.heading_text, d.cell_text
