-- Text slice C task C4 fix round 1 (review M1): at most one cell row and one label row per position and field in int_text_class_source,
-- and one lead heading row. The read takes value, rule and rule key by separate any_value; two instrument_text rules firing on one text
-- (two conditional rules with overlapping conditions) could mix them. Ceiling 0, error (measured 0: test class_text_rule_overlap keeps
-- the rules disjoint).
select accession, context_id, source, field, count(*) as rows_stated
from {{ ref('int_text_class_source') }}
group by accession, context_id, source, field
having count(*) > 1
