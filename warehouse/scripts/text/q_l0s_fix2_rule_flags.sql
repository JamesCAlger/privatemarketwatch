-- Text slice L task L0 fix round 2: rate_role rules that carry pik_margin, by fund and flag (the rules the generator
-- flagged), from int_text_rate_rule. Read-only.
select cik, pik_margin, count(*) as rules from int_text_rate_rule
where action = 'rate_role' and pik_margin is not null group by all order by 1, 2
