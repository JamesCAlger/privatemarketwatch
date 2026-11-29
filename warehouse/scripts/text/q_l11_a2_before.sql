-- L11 A2: Ares label issuer parts that end in a comma, by rule format and whether the position is published, with an example
select l.cik, json_extract_string(s.parameter, '$.format') as fmt, count(*) as parts, count(*) filter (where pc.accession is not null) as published, any_value(p.text) as example, any_value(l.label) as label
from int_label_part p join int_label l using (accession, context_id)
join stg_reading_rule s on s.rule_id = p.rule_id and s.action = 'label_split'
left join int_page_name_cell pc on pc.accession = p.accession and pc.context_id = p.context_id
where p.part = 'issuer' and regexp_matches(p.text, ',\s*$')
group by 1, 2 order by 1, 2
