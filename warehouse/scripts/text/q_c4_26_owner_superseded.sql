-- C4 fix round 1 owner list docs/c4_class_superseded_sections.csv (scripts/text/l8_export_list.py): superseded_section_heading rows
-- (ruling 18) grouped by fund, the section heading that leads (the nearest that states a category) and the earlier section heading the
-- heading model keeps above it (a conflicting category: it gives no field). positions, quarters, one example with its issuer. Page layout,
-- not a disagreement: no owner decision is needed (slice P limit, tests/baseline_int_position_heading_sibling_sections.sql).
select h.cik, f.fund_name, ra.text_printed as section_heading, r.heading_value as section_category
    , rh.text_printed as superseded_heading, h.held_value as superseded_category
    , count(distinct h.accession || '|' || h.context_id) as positions
    , count(distinct h.report_date) as quarters, min(h.report_date) as first_quarter, max(h.report_date) as last_quarter
    , min(h.accession || '|' || h.context_id) as example
    , min_by(i.value, h.accession || '|' || h.context_id) as example_issuer
    , 'None: page layout. The earlier section gives no class to these positions.' as question
from int_text_class_held h
join int_text_class_read r on r.accession = h.accession and r.context_id = h.context_id and r.field = 'category'
left join int_class_text_rule ra on ra.rule_id = r.heading_rule_id
left join int_class_text_rule rh on rh.rule_id = h.held_rule_id
left join dim_fund f on f.cik = h.cik
left join int_text_name_read i on i.accession = h.accession and i.context_id = h.context_id and i.part = 'issuer'
where h.constraint_name = 'superseded_section_heading'
group by h.cik, f.fund_name, ra.text_printed, r.heading_value, rh.text_printed, h.held_value
order by positions desc, h.cik, section_heading, superseded_heading
