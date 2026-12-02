-- Equal numbers alone cannot prove that a vanished finding changed identity.
select finding_id, state, closed
from {{ ref('ledger_state') }}
where resolved_reason = 'id_changed'
  and (state is distinct from 'not_produced' or closed is distinct from false)
