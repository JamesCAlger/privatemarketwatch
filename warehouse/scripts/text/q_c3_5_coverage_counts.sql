-- C3 counts per fund and source from int_class_text_coverage: texts, texts by status, positions, rules, dead rules; and from int_class_text_rule: rules, states_no_class, conditional, dated, unsure. Screen rows from int_class_text_screen.
with c as (select cik, source, count(*) texts, count(*) filter (where status = 'mapped') mapped, count(*) filter (where status = 'unmapped') unmapped,
              count(*) filter (where status = 'conflict') conflicts, count(*) filter (where status = 'no_text') no_text, sum(positions) positions, sum(rules_dead) dead
           from int_class_text_coverage group by 1, 2),
r as (select cik, source, count(*) rules, count(*) filter (where states_no_class) no_class, count(*) filter (where under_category is not null) conditional,
             count(*) filter (where valid_from is not null or valid_to is not null) dated, count(*) filter (where unsure_other is not null) unsure
      from int_class_text_rule group by 1, 2),
s as (select cik, count(*) screen from int_class_text_screen group by 1)
select c.*, r.rules, r.no_class, r.conditional, r.dated, r.unsure, coalesce(s.screen, 0) screen
from c left join r using (cik, source) left join s using (cik) order by 1, 2
