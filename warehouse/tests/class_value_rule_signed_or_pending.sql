-- Slice 6 S10a guard (2026-12-15; plan S10a "Guard"): an unsigned class rule cannot sit unseen again. One row per fund and rule key
-- of seed class_value_rule that has candidates in this build (int_class_value_candidate) and is neither signed
-- (class_value_rule_signed) nor behind an open pending-rule finding of that fund (int_owner_rule_pending_finding, its ledger state
-- not closed). A key with no candidates is allowed: nothing would change (seven _unsure_basis keys have none on 2026-12-15).
-- Note: the plan lets the owner close a pending-rule finding with a "not signed" disposition; that disposition would make this test
-- fail for the key while it keeps candidates. The brief of 2026-12-15 asks for an open finding; a "not signed" ruling then needs the
-- key retired from the seed or the guard amended by the owner. Error, ceiling 0.
with candidate as (
    select distinct cik, rule as rule_key
    from {{ ref('int_class_value_candidate') }}
    where rule in (select rule_key from {{ ref('class_value_rule') }})
)

, signed as (
    select rule_key from {{ ref('class_value_rule_signed') }} where rule_key is not null
)

, pending_open as (
    select f.cik, f.rule_key
    from {{ ref('int_owner_rule_pending_finding') }} f
    join {{ ref('ledger_state') }} s on s.finding_id = 'int_owner_rule_pending_finding:' || f.finding_id
    where not s.closed
)

select c.cik, c.rule_key, 'rule key with candidates, neither signed nor behind an open pending-rule finding' as problem
from candidate c
where c.rule_key not in (select rule_key from signed)
  and not exists (select 1 from pending_open p where p.cik = c.cik and p.rule_key = c.rule_key)
