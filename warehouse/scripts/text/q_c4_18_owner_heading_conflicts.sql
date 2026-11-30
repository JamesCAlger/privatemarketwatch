-- C4 owner list docs/c4_class_heading_conflicts.csv (scripts/text/l8_export_list.py): heading_conflict held rows grouped by fund, field,
-- the nearest heading that states the field (it leads) and the farther heading that states a different value (held). Fix round 1
-- (ruling 18): headings of a conflicting category are superseded sections (docs/c4_class_superseded_sections.csv); what is left here is a
-- different lien under headings of one category family. positions over all quarters, first and last quarter, one example with its issuer.
select h.cik, f.fund_name, h.field, ra.text_printed as nearest_heading, r.heading_value as nearest_value
    , rh.text_printed as farther_heading, h.held_value as farther_value
    , r.value as published, r.source as published_from
    , count(*) as positions, min(h.report_date) as first_quarter, max(h.report_date) as last_quarter
    , min(h.accession || '|' || h.context_id) as example
    , min_by(i.value, h.accession || '|' || h.context_id) as example_issuer
    , 'Two debt section headings of different liens sit above these positions; the nearest is published. Most look like an earlier section the heading model keeps (slice P limit). Confirm the nearest is right.' as question
from int_text_class_held h
join int_text_class_read r on r.accession = h.accession and r.context_id = h.context_id and r.field = h.field
left join int_class_text_rule ra on ra.rule_id = r.heading_rule_id
left join int_class_text_rule rh on rh.rule_id = h.held_rule_id
left join dim_fund f on f.cik = h.cik
left join int_text_name_read i on i.accession = h.accession and i.context_id = h.context_id and i.part = 'issuer'
where h.constraint_name = 'heading_conflict'
group by h.cik, f.fund_name, h.field, ra.text_printed, r.heading_value, rh.text_printed, h.held_value, r.value, r.source
order by positions desc, h.cik, h.field, nearest_heading, farther_heading
