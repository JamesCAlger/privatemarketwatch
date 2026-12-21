-- Owner ruling 2026-12-21 (slice 7 Part 2 account item 9): int_correction_name labels a name correction 'rejected|target_not_position'
-- when, and only when, its target is not a position after corrections (int_row_corrected), as int_correction_application does. The
-- accepted values of int_correction_name.outcome_key were widened by that one label; this test keeps it off real positions. One row per
-- target that breaks the rule either way: labelled but a position (the label would hide a real correction), or not a position but
-- labelled otherwise (the two models would disagree again, as the 2 targets of 2026-11-28 did). Ceiling 0, error.
with position_after as (
    select distinct accession, context_id from {{ ref('int_row_corrected') }}
)

select
    n.correction_id
    , n.accession
    , n.context_id
    , n.outcome_key
    , p.accession is not null as is_position_after
from {{ ref('int_correction_name') }} n
left join position_after p on p.accession = n.accession and p.context_id = n.context_id
where (n.outcome_key = 'rejected|target_not_position') = (p.accession is not null)
