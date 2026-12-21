-- Totals slice T8: THIS TEST IS STRUCTURAL. The other rules of the contract (ledger/README.md), as the record script
-- enforces them. Fails with one row per decision and broken rule:
--   the line's keys are not exactly the contract's (a key outside the hash could be edited unseen)
--   by is not owner, agent:<run id>, check:<name> or judges:<run id>
--   an agent records anything but a proposal (agents propose; a person or a deterministic check decides)
--   judges:<run id> records anything but a disposition or a fix_recorded, or for a check and outcome not switched on
--   (seed ledger_judge_check; close for a disposition, fix for a fix_recorded) on the decision's date
--   at is not a date written YYYY-MM-DD
--   finding_id, check, cik, seen or reason missing; finding_id not prefixed by its check
--   a fix_recorded without fix_ref, or a fix_ref on another kind
-- Ceiling 0, error.
with d as (select * from {{ ref('stg_ledger_decision') }})
select decision_id, 'keys are not the contract''s: ' || array_to_string(line_keys, ',') as problem
from d
where line_keys <> ['at', 'by', 'check', 'cik', 'class', 'decision_id', 'evidence', 'finding_id', 'fix_ref', 'kind', 'reason', 'seen']
union all
select decision_id, 'by is not owner, agent:<run id>, check:<name> or judges:<run id>: ' || coalesce(decided_by, '(none)')
from d
where not regexp_full_match(coalesce(decided_by, ''), 'owner|(agent|check|judges):[A-Za-z0-9._-]+')
union all
select decision_id, 'an agent may only propose: ' || kind
from d
where decided_by like 'agent:%' and kind <> 'proposal'
union all
select decision_id, 'at is not a YYYY-MM-DD date: ' || coalesce(decided_at_text, '(none)')
from d
where decided_at is null or not regexp_full_match(decided_at_text, '[0-9]{4}-[0-9]{2}-[0-9]{2}')
union all
select decision_id, 'a required field is missing'
from d
where finding_id is null or "check" is null or cik is null or seen is null or trim(coalesce(reason, '')) = ''
union all
select decision_id, 'finding_id is not prefixed by its check'
from d
where not starts_with(coalesce(finding_id, ''), coalesce("check", '') || ':')
union all
select decision_id, 'fix_recorded without fix_ref'
from d
where kind = 'fix_recorded' and trim(coalesce(fix_ref, '')) = ''
union all
select decision_id, 'fix_ref on a ' || kind
from d
where kind <> 'fix_recorded' and fix_ref is not null
union all
select decision_id, 'judges may only record a disposition or a fix_recorded: ' || kind
from d
where decided_by like 'judges:%' and kind not in ('disposition', 'fix_recorded')
union all
select d.decision_id, 'judges are not switched on for this check and outcome on that date: ' || coalesce(d."check", '')
from d
where d.decided_by like 'judges:%'
  and not exists (
      select 1 from {{ ref('ledger_judge_check') }} j
      where j."check" = d."check" and j.switched_on <= d.decided_at
        and j.outcome = case d.kind when 'disposition' then 'close' when 'fix_recorded' then 'fix' end
        and (j.switched_off is null or d.decided_at < j.switched_off))
