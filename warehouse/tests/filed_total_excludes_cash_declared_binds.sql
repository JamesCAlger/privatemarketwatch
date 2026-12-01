-- Totals slice T10: the macro filed_total_excludes_cash_declared binds the caller's cik, not the rule table's own. Error,
-- ceiling 0. For every fund and date of fact_fund_period, the macro (called as fact_fund_period calls it, with
-- unqualified column names) must equal an independent, qualified test of the same rule. Before the T10 fix the macro was
-- true for every fund once any fund declared the rule (scripts/totals/q_t10_4_declared_binding.sql). FALSE POSITIVE
-- guard: when a rule exists, some fund in scope that does not declare it must come out false (a row
-- no_undeclared_fund_false otherwise).
with funds as (
    select distinct cik, report_date from {{ ref('fact_fund_period') }}
)

, evaluated as (
    select cik, report_date
        , {{ filed_total_excludes_cash_declared('cik', 'report_date') }} as by_macro
    from funds
)

, independent as (
    select e.cik, e.report_date, e.by_macro
        , exists (select 1 from {{ ref('stg_reading_rule') }} r
                  where r.action = 'filed_total_excludes_cash' and r.cik = e.cik
                    and (r.valid_from is null or e.report_date >= r.valid_from)
                    and (r.valid_to is null or e.report_date <= r.valid_to)) as by_rule
    from evaluated e
)

select cik, report_date, by_macro, by_rule, 'macro_differs' as problem
from independent
where by_macro <> by_rule
union all
select null, null, null, null, 'no_undeclared_fund_false'
where exists (select 1 from {{ ref('stg_reading_rule') }} where action = 'filed_total_excludes_cash')
  and not exists (select 1 from independent where not by_macro and not by_rule)
