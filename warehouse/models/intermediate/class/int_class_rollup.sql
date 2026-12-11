-- Text slice C task C2: the roll-up rules from slice C's three read fields (category, lien, instrument_type) and the
-- issuer kind to production's six class fields, one row per rule (seed class_rollup), with its specificity: the number
-- of its four keys that are not '*'. A key '*' matches any value, including none; '(empty)' matches only a field with no
-- value; any other key matches that value exactly. For each combination and target field the matching rule of highest
-- specificity applies (macro class_rollup_match); two matching rules of equal specificity are an error
-- (tests/class_rollup_no_tie.sql). target_status 'undecided' means production decides that field from something these
-- keys do not hold (words in a fund's name), so no value is given. A combination has a roll-up only when all six fields
-- resolve (tests/class_rollup_covers_allowed.sql). Global: no fund appears here. This maps values to values; it reads
-- no printed text (task C3 maps text to these values).
select
    rule_id
    , category
    , lien
    , instrument_type
    , issuer_kind
    , target_field
    , target_value
    , target_status
    , (case when category <> '*' then 1 else 0 end
       + case when lien <> '*' then 1 else 0 end
       + case when instrument_type <> '*' then 1 else 0 end
       + case when issuer_kind <> '*' then 1 else 0 end) as specificity
    , reason
from {{ ref('class_rollup') }}
