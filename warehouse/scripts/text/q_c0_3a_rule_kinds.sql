-- C0 section 3: reading rules held in the wrapper copies (stg_reading_rule), per fund: count by rule_class, target and action, and how many have a label, label pattern, member, axis, accession or feature selector.
select cik, rule_class, target, action, count(*) rules,
       count(*) filter (where sel_label is not null) with_label, count(*) filter (where sel_label_pattern is not null) with_label_pattern,
       count(*) filter (where sel_member is not null) with_member, count(*) filter (where sel_accession is not null) with_accession,
       count(*) filter (where sel_feature is not null) with_feature, count(*) filter (where valid_to is not null) closed,
       min(origin) origin_min, max(origin) origin_max
from stg_reading_rule group by all order by cik, rule_class, target, action
