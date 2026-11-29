-- C4 owner list docs/c4_class_heading_conflicts.csv (scripts/text/l8_export_list.py): heading_conflict held rows grouped by fund, field,
-- the nearest heading that states the field (it leads) and the farther heading that states a different value (held). positions over all
-- quarters, first and last quarter, one example. Most are a section heading of a higher level that the heading model keeps above a
-- lower-level section that replaced it on the page; the read takes the nearest.
select h.cik, h.field, ra.text_printed as nearest_heading, r.heading_value as nearest_value
    , rh.text_printed as farther_heading, h.held_value as farther_value
    , r.value as published, r.source as published_from
    , count(*) as positions, min(h.report_date) as first_quarter, max(h.report_date) as last_quarter
    , min(h.accession || '|' || h.context_id) as example
from int_text_class_held h
join int_text_class_read r on r.accession = h.accession and r.context_id = h.context_id and r.field = h.field
left join int_class_text_rule ra on ra.rule_id = r.heading_rule_id
left join int_class_text_rule rh on rh.rule_id = h.held_rule_id
where h.constraint_name = 'heading_conflict'
group by all
order by positions desc, h.cik, h.field, nearest_heading, farther_heading
