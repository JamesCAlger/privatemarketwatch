-- Text slice L task L6 fix round 1 (2026-11-28): the verdict of each proposed label_split rule: the ladder of int_text_name_proposal_ladder (one proposal at a
-- time) and the one check that compares proposals WITH EACH OTHER. One row per (run_id, unit_key). A measurement the owner reads; nothing is published from it.
--
-- conflicts_with_accepted   two proposals of one run that both pass the whole ladder (verdict accepted_by_check there), are for the same fund, carry date
--                           ranges that overlap, and where either pattern fits a core of the other's unit. Written together, a label that fits both would
--                           match two rules and become unparsed (ambiguous). Both units get this verdict. `conflicts_with` lists the other unit keys. The owner
--                           resolves it by naming ONE unit (accepted_rules_to_wrappers.py --kind name --freeze --units KEY): the writer refuses to freeze two
--                           units that conflict. Two accepted proposals of one fund that fit disjoint labels (or whose dates do not overlap) do not conflict.
-- Every other value of verdict is the ladder's (see that model): invalid_reply, cannot_tell, unstable, loader_refused, rule_unusable, cases_fail, rebuild_fails,
-- page_disagrees, page_covers_too_few, would_break_other_labels, runs_differ, accepted_by_check. owner_acceptance is 'needed' for accepted_by_check only.
-- Agreement with the page is consistency, not correctness; no page was read by a person.
with ladder as (
    select * from {{ ref('int_text_name_proposal_ladder') }}
)

, candidate as (
    select run_id, unit_key, cik, pattern, valid_from, valid_to from ladder where verdict = 'accepted_by_check'
)

, unit_core as (
    select distinct unit_key, core from {{ ref('int_text_name_unit_member') }}
)

, conflict as (
    select a.run_id, a.unit_key, b.unit_key as other_key
    from candidate a
    join candidate b
        on b.run_id = a.run_id and b.cik = a.cik and b.unit_key <> a.unit_key
        and a.valid_from <= b.valid_to and b.valid_from <= a.valid_to
    where exists (select 1 from unit_core c where c.unit_key = b.unit_key and regexp_full_match(c.core, a.pattern))
       or exists (select 1 from unit_core c where c.unit_key = a.unit_key and regexp_full_match(c.core, b.pattern))
)

, conflict_list as (
    select run_id, unit_key, string_agg(other_key, ',' order by other_key) as conflicts_with from conflict group by 1, 2
)

select
    l.* exclude (verdict, owner_acceptance)
    , case when k.unit_key is not null then 'conflicts_with_accepted' else l.verdict end as verdict
    , case when k.unit_key is null and l.verdict = 'accepted_by_check' then 'needed' end as owner_acceptance
    , k.conflicts_with
from ladder l
left join conflict_list k on k.run_id = l.run_id and k.unit_key = l.unit_key
