-- Every footnote_status rule's family is the family of at least one printed footnote of its fund (a rule that matches
-- nothing was keyed on a family the frozen function no longer gives, or on another fund). Returns the dead rules.
select r.rule_id, r.cik, r.family_key, r.example_text
from {{ ref('int_footnote_rule') }} r
where not exists (
    select 1 from {{ ref('int_footnote_printed') }} f where f.cik = r.cik and f.family_key = r.family_key)
