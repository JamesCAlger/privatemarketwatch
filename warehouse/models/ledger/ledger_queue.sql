-- Slice 6 S9 (2026-12-15; plan S9, spec 2.7): the queue. One row per row of ledger_state (every produced finding, and every finding
-- id a decision names that is no longer produced), with what the status file shows: field, reason or group and kind
-- (ledger_finding_attribute), size (ledger_finding_size) and next_step. Read by scripts/ledger_status.py, which writes
-- docs/ledger_status.md.
--
-- next_step   none    the finding is closed (disposed or resolved)
--             owner   kind owner (a rule waits for the owner's signature) or to_confirm (a side observation); or a finding of
--                     another kind than fix_only on which a proposal waits (spec 2.7: "a proposal waits")
--             agent   kind fix_only (a fix is needed, whatever was proposed); or any other finding with no proposal yet (the
--                     disposable kinds, and the older sources with no kind)
-- Size orders the queue; it is not a measure of error.
select
    s.finding_id
    , s."check"
    , s.cik
    , a.field
    , a.reason_or_group
    , a.kind
    , z.positions
    , z.latest_report_date
    , z.fair_value_latest
    , z.fair_value_all
    , z.size_basis
    , z.size_null_reason
    , s.state
    , s.closed
    , s.produced
    , s.proposals
    , s.summary
    , case
        when s.closed then 'none'
        when a.kind in ('owner', 'to_confirm') then 'owner'
        when a.kind = 'fix_only' then 'agent'
        when coalesce(s.proposals, 0) > 0 then 'owner'
        else 'agent'
      end as next_step
from {{ ref('ledger_state') }} s
left join {{ ref('ledger_finding_attribute') }} a on a.finding_id = s.finding_id
left join {{ ref('ledger_finding_size') }} z on z.finding_id = s.finding_id
