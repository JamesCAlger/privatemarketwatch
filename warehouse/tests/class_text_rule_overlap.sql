-- Text slice C task C3: no two class_text rules of one fund, source and text key are in force at the same time under overlapping
-- conditions (an empty under_category overlaps every condition; two lists overlap when they share a category). Open dates are
-- unbounded. Ceiling 0, error: an overlap would give one position two values for one text. The loader refuses the same case; this
-- test checks the loaded rows independently.
select a.cik, a.source, a.text_key, a.rule_id as rule_a, b.rule_id as rule_b
from {{ ref('int_class_text_rule') }} a
join {{ ref('int_class_text_rule') }} b
    on b.cik = a.cik and b.source = a.source and b.text_key = a.text_key and b.rule_id > a.rule_id
where coalesce(a.valid_from, date '0001-01-01') <= coalesce(b.valid_to, date '9999-12-31')
  and coalesce(b.valid_from, date '0001-01-01') <= coalesce(a.valid_to, date '9999-12-31')
  and (a.under_category is null or b.under_category is null or len(list_intersect(a.under_category, b.under_category)) > 0)
