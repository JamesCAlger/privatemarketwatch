-- Text slice L task L6 (2026-11-28): the proposed label_split rules of the agent run, one row per (run_id, unit_key, run_order), as typed
-- columns with the unit's fund and dates. PROPOSALS, NOT RULES: nothing downstream may publish from it. Slice R's equivalent is
-- int_text_rate_proposed.
-- usable      the proposal answered `rule`, the loader accepted the rule when it was turned into seeds (loader_ok), the pattern is not empty,
--             its parts are a list and the unit is a proposable unit of int_text_name_worklist. Only usable rows are checked.
-- parts       the part names in group order; separators the texts between parts (JSON lists in the seed).
-- valid_from, valid_to   the dates the accepted rule would carry: the unit's first and last report date. Bounded on purpose (a later
--             quarter needs a new unit and a new check; an open end would also cover quarters no check has seen).
-- format_name the format the accepted rule would carry: 'proposed_' and the unit key (two rules of one fund and format may not overlap in time).
select
    r.run_id
    , r.unit_key
    , r.run_order
    , r.answer
    , r.pattern
    , r.loader_ok = 'true' as loader_ok
    , r.loader_message
    , try_cast(nullif(r.confidence, '') as double) as confidence
    , r.note
    , from_json(nullif(r.parts_json, ''), '["VARCHAR"]') as parts
    , coalesce(from_json(nullif(r.separators_json, ''), '["VARCHAR"]'), []::VARCHAR[]) as separators
    , w.cik
    , w.first_report_date as valid_from
    , w.last_report_date as valid_to
    , 'proposed_' || r.unit_key as format_name
    , r.answer = 'rule' and r.loader_ok = 'true' and coalesce(r.pattern, '') <> ''
        and from_json(nullif(r.parts_json, ''), '["VARCHAR"]') is not null
        and w.unit_key is not null and w.proposable and w.proposal_kind = 'label_split' as usable
from {{ ref('text_name_proposed_rule') }} r
left join {{ ref('int_text_name_worklist') }} w on w.unit_key = r.unit_key
