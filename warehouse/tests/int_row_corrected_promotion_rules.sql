-- Slice 5 Task 3, a stop condition of the brief made a rule: a context corrections make a position must have the role
-- its row reason allows. correction_supplies_fair_value: not_schedule by rule 3; correction_supplies_term: unresolved
-- by rule 7 or 9; correction_adds_row: not a position, by rule 1 (the issuer-axis context with no investment
-- identifier member, as measured for the 8 row_add positions; any other rule fails until it is looked at).
-- Totals slice T1: rule 10 splits rule 1; an issuer-axis context that carries the investment fair value at the period
-- end is now aggregate by rule 10. The 8 measured row_add positions are such contexts, so correction_adds_row also
-- allows aggregate by rule 10 (both are rule 1's contexts: no investment identifier member). Nothing else changed.
-- Totals slice T2 (T1 review minor 3): narrowed. On a rule 10 aggregate, correction_adds_row is allowed only where the
-- aggregate's kinds are exactly [issuer] (int_aggregate). T2 measured the 8 (scripts/totals/q_t2_add_row_sum.sql): none
-- equals the sum of its issuer's other published positions, so none is a published issuer subtotal; all 8 are issuer
-- only. A correction adding a row on a class, industry, affiliation or fund total fails here.
-- Also fails on a promoted row that is not published (scope other than fund).
select r.accession, r.context_id, r.cik, r.report_date, r.row_reason, r.role_filed, r.role_rule_filed, r.scope
from {{ ref('int_row_corrected') }} r
left join {{ ref('int_aggregate') }} a on a.accession = r.accession and a.context_id = r.context_id
where r.row_reason <> 'filed'
  and (
    not case r.row_reason
        when 'correction_supplies_fair_value' then r.role_filed = 'not_schedule' and r.role_rule_filed = 3
        when 'correction_supplies_term' then r.role_filed = 'unresolved' and r.role_rule_filed in (7, 9)
        when 'correction_adds_row' then (r.role_filed = 'not_schedule' and r.role_rule_filed = 1)
            or (r.role_filed = 'aggregate' and r.role_rule_filed = 10 and coalesce(a.kinds = ['issuer'], false))
        else false
      end
    or not r.is_published
  )
