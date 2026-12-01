-- T10: does the macro filed_total_excludes_cash_declared bind its cik to the outer row? As compiled today the
-- unqualified cik inside the subquery resolves to the rule table's own column (always true when any rule exists).
-- Compared with the same test written with the outer column qualified. Read-only.
select f.cik
    , bool_and(exists (select 1 from stg_reading_rule declared_rule
                       where declared_rule.action = 'filed_total_excludes_cash' and declared_rule.cik = cik)) as as_compiled
    , bool_and(exists (select 1 from stg_reading_rule declared_rule
                       where declared_rule.action = 'filed_total_excludes_cash' and declared_rule.cik = f.cik)) as qualified
from fact_fund_period f group by 1 order by 1
