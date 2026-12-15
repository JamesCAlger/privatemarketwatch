-- Totals slice T8 (2026-11-30): the state of every finding. One row per finding id: every finding this build produces
-- (ledger_finding) and every finding id a recorded decision names that this build no longer produces.
--
-- The deciding decision is the latest (largest seq, the order of the recorded hash list) decision of a kind that
-- decides (seed ledger_decision_kind.decides: disposition, fix_recorded, check_repair_request) with the finding's id. A
-- decision applies only to its own finding id. A proposal never decides.
--
-- state
--   open                    no decision
--   proposed                only proposals
--   disposed                the deciding decision is a disposition and its seen equals the finding's seen today
--   reopened                the deciding decision is a disposition or a fix_recorded and its seen differs: the numbers
--                           changed (owner answer 2; a fix_recorded likewise since T8 fix round 1). Not closed; it
--                           needs a new decision.
--   check_repair_requested  the deciding decision is a check_repair_request and the finding is still produced: the
--                           check misfires. NOT closed; it clears when the repaired check no longer produces the finding
--                           (then resolved, reason check_repaired; final fix wave, ruling 25, 2026-12-01).
--   fix_recorded            the deciding decision is a fix_recorded and the finding is still produced with the numbers the
--                           fix saw: the fix has not taken effect in this build (or did not fix it). Not closed.
--   resolved                the finding is no longer produced, a decision names it and a cause is known
--                           (ledger_orphan_decision, resolved_reason check_repaired or fixed). Closed.
--   not_produced            (T8 fix round 1) the finding is no longer produced, a decision names it and no cause is known
--                           (no fix recorded; also a decision on an id no build produced). An id_changed candidate
--                           with equal numbers is only a possible identity match and stays here, NOT closed.
-- closed is true for disposed and resolved only (not for not_produced). A later proposal does not change a deciding
-- decision's state; it is counted in proposals.
with finding as (
    select * from {{ ref('ledger_finding') }}
)

, decision as (
    select d.*, k.decides
    from {{ ref('stg_ledger_decision') }} d
    left join {{ ref('ledger_decision_kind') }} k on k.kind = d.kind
)

, deciding as (
    select *
    from decision
    where decides
    qualify row_number() over (partition by finding_id order by seq desc nulls last) = 1
)

, per_finding as (
    select
        finding_id
        , count(*) as decisions
        , count(*) filter (where kind = 'proposal') as proposals
        , max_by(decision_id, seq) filter (where kind = 'proposal') as latest_proposal_id
    from decision
    group by finding_id
)

-- Keep lifetime counts for audit. Only current evidence after the last decision can await review.
, pending as (
    select distinct p.finding_id
    from decision p
    join finding f on f.finding_id = p.finding_id and f.seen = p.seen
    left join deciding d on d.finding_id = p.finding_id
    where p.kind = 'proposal' and (d.finding_id is null or p.seq > d.seq)
)

, produced as (
    select
        f.finding_id
        , f."check"
        , f.cik
        , f.report_date
        , f.summary
        , f.seen
        , true as produced
        , case
            when d.kind = 'disposition' and d.seen = f.seen
                and a.kind in ('disposable', 'disposable_citation', 'owner') then 'disposed'
            when d.kind = 'disposition' then 'reopened'
            when d.kind = 'fix_recorded' and d.seen is distinct from f.seen then 'reopened'
            when d.kind = 'check_repair_request' then 'check_repair_requested'
            when d.kind = 'fix_recorded' then 'fix_recorded'
            when pending.finding_id is not null then 'proposed'
            else 'open'
          end as state
        , cast(null as varchar) as resolved_reason
        , d.decision_id as deciding_decision_id
        , d.kind as deciding_kind
        , d.disposition_class as deciding_class
        , d.decided_by as deciding_by
        , d.decided_at as deciding_at
        , d.seen as deciding_seen
        , coalesce(p.decisions, 0) as decisions
        , coalesce(p.proposals, 0) as proposals
        , p.latest_proposal_id
        , pending.finding_id is not null as proposal_pending
    from finding f
    left join {{ ref('ledger_finding_attribute') }} a on a.finding_id = f.finding_id
    left join pending on pending.finding_id = f.finding_id
    left join deciding d on d.finding_id = f.finding_id
    left join per_finding p on p.finding_id = f.finding_id
)

, gone as (
    select
        o.finding_id
        , any_value(o."check") as "check"
        , any_value(o.cik) as cik
        , case
            when bool_or(o.reason_gone = 'check_repaired') then 'check_repaired'
            when bool_or(o.reason_gone = 'fixed') then 'fixed'
            when bool_or(o.reason_gone = 'id_changed') then 'id_changed'
            else 'not_produced'
          end as resolved_reason
    from {{ ref('ledger_orphan_decision') }} o
    group by o.finding_id
)

, unioned as (
select * from produced
union all by name
select
    g.finding_id
    , g."check"
    , g.cik
    , cast(null as date) as report_date
    , cast(null as varchar) as summary
    , cast(null as varchar) as seen
    , false as produced
    , case when g.resolved_reason in ('check_repaired', 'fixed') then 'resolved' else 'not_produced' end as state
    , g.resolved_reason
    , d.decision_id as deciding_decision_id
    , d.kind as deciding_kind
    , d.disposition_class as deciding_class
    , d.decided_by as deciding_by
    , d.decided_at as deciding_at
    , d.seen as deciding_seen
    , p.decisions
    , p.proposals
    , p.latest_proposal_id
    , false as proposal_pending
from gone g
left join deciding d on d.finding_id = g.finding_id
left join per_finding p on p.finding_id = g.finding_id
)

select *, state in ('disposed', 'resolved') as closed
from unioned
