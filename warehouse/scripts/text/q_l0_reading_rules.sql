-- Text slice L measurement 3, 2026-11-26: what the wrapper copies' reading_rules hold today (loaded as stg_reading_rule),
-- by fund, target, action and origin. Shows whether any rule targets issuer or instrument text. Read-only.
select cik, target, action, origin, rule_class, count(*) as rules, any_value(left(coalesce(sel_label_pattern, sel_label, parameter, ''), 60)) as example
from stg_reading_rule group by 1, 2, 3, 4, 5 order by 1, 6 desc
