-- Totals slice T2 (invariant, error): a twin names a kept twin of the same accession, date and kinds with the same fair
-- value; the kept twin is itself not a twin (no chains); a twin and its kept twin are rule 10 aggregates with a non-zero
-- value. A failure means the twin rule in int_aggregate broke, not that a filer erred.
select a.accession, a.context_id, a.twin_of
    , case
        when k.context_id is null then 'kept twin not found'
        when k.twin_of is not null then 'kept twin is itself a twin'
        when a.fair_value is distinct from k.fair_value then 'fair values differ'
        when a.kinds is distinct from k.kinds or a.report_date is distinct from k.report_date then 'kinds or date differ'
        when a.role_rule <> 10 or k.role_rule <> 10 then 'not a tagged aggregate'
        when a.fair_value = 0 then 'zero value'
      end as problem
from {{ ref('int_aggregate') }} a
left join {{ ref('int_aggregate') }} k on k.accession = a.accession and k.context_id = a.twin_of
where a.twin_of is not null
  and (
    k.context_id is null
    or k.twin_of is not null
    or a.fair_value is distinct from k.fair_value
    or a.kinds is distinct from k.kinds
    or a.report_date is distinct from k.report_date
    or a.role_rule <> 10 or k.role_rule <> 10
    or a.fair_value = 0
  )
