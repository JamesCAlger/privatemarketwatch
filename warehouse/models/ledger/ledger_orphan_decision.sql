-- Totals slice T8 (2026-11-30): every recorded decision whose finding this build no longer produces. One row per
-- decision. Listed, never dropped. The record script refuses a finding id the last build did not produce, so a decision
-- becomes an orphan only when a later build stops producing its finding.
--
-- reason_gone (the first that applies, same for every orphan decision of one finding id)
--   check_repaired  (final fix wave, ruling 25, 2026-12-01) the finding's deciding decision (the latest by seq of a kind
--                   that decides, seed ledger_decision_kind) is a check_repair_request: the check was repaired and no
--                   longer produces the finding (production's rule of 2026-11-04). The ledger cannot tell a repair
--                   from another change that removed the finding.
--   fixed           a fix_recorded decision exists for the finding id: the fix took effect (or something else removed
--                   the finding; the ledger cannot tell which)
--   id_changed      no fix recorded, and a finding of the same check and fund is produced today with exactly the
--                   decision's seen numbers: probably the same finding under a new id (for example a reworded label in a
--                   block id, T6 ruling 19). candidate_finding_ids lists them. The decision is NOT carried to the new id:
--                   a person records it again against the new id.
--                   Equal numbers can also belong to another block or quarter. This candidate reason does not close
--                   the old finding in ledger_state; its state remains not_produced until supported resolution.
--   not_produced    none of these: the finding is gone and the cause is not known (fixed by a change no decision
--                   recorded, or an id that changed together with its numbers)
with decision as (
    select * from {{ ref('stg_ledger_decision') }}
)

, finding as (
    select finding_id, "check", cik, seen from {{ ref('ledger_finding') }}
)

, orphan as (
    select d.*
    from decision d
    anti join finding f on f.finding_id = d.finding_id
)

, fixed as (
    select distinct finding_id from orphan where kind = 'fix_recorded'
)

, repaired as (
    select o.finding_id
    from orphan o
    join {{ ref('ledger_decision_kind') }} k on k.kind = o.kind
    where k.decides
    qualify row_number() over (partition by o.finding_id order by o.seq desc nulls last) = 1
        and o.kind = 'check_repair_request'
)

, candidate as (
    select o.decision_id, list_sort(list(distinct f.finding_id)) as candidate_finding_ids
    from orphan o
    join finding f on f."check" = o."check" and f.cik = o.cik and f.seen = o.seen
    group by o.decision_id
)

select
    o.decision_id
    , o.finding_id
    , o."check"
    , o.cik
    , o.kind
    , o.disposition_class
    , o.fix_ref
    , o.decided_by
    , o.decided_at
    , o.seen
    , o.reason
    , o.seq
    , case
        when rp.finding_id is not null then 'check_repaired'
        when fx.finding_id is not null then 'fixed'
        when c.decision_id is not null then 'id_changed'
        else 'not_produced'
      end as reason_gone
    , c.candidate_finding_ids
from orphan o
left join repaired rp on rp.finding_id = o.finding_id
left join fixed fx on fx.finding_id = o.finding_id
left join candidate c on c.decision_id = o.decision_id
