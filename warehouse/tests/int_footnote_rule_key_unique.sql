-- Key of int_footnote_rule. Returns the duplicated keys.
select rule_id, count(*) as n from {{ ref('int_footnote_rule') }} group by 1 having count(*) > 1
