-- Totals slice T8: THIS TEST IS STRUCTURAL. Every decision's kind is in seed ledger_decision_kind; a disposition has a
-- class of seed ledger_disposition_class; a class is allowed only on a disposition or on a proposal (a proposed class),
-- and only from the seed. A check_repair_request is a kind, never a class. Ceiling 0, error.
select d.decision_id, 'kind not in the list: ' || coalesce(d.kind, '(none)') as problem
from {{ ref('stg_ledger_decision') }} d
anti join {{ ref('ledger_decision_kind') }} k on k.kind = d.kind
union all
select d.decision_id, 'disposition without a class'
from {{ ref('stg_ledger_decision') }} d
where d.kind = 'disposition' and d.disposition_class is null
union all
select d.decision_id, 'class not in the list: ' || d.disposition_class
from {{ ref('stg_ledger_decision') }} d
where d.disposition_class is not null
  and d.disposition_class not in (select class from {{ ref('ledger_disposition_class') }})
union all
select d.decision_id, 'class on a ' || d.kind
from {{ ref('stg_ledger_decision') }} d
where d.disposition_class is not null and d.kind not in ('disposition', 'proposal')
