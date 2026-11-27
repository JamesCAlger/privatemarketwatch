-- Text slice L task L2 fix round 1: the CUT of every label_split rule, not only its fit. Each rule carries `cases` in its
-- parameter (a core text and the text of every part its pattern names; a part the pattern leaves empty is not listed). The
-- loader checks them with Python re; this test checks them with DuckDB (RE2), the engine that runs: the label fits, and every
-- part the rule names equals the case's text. Core texts are what int_label_read hands the rule: the label with the row number,
-- affiliation segment and marker already cut out (controller ruling 13), so a held number such as "Pikes Peak CLO 3" is in the
-- issuer. A rule with no case fails here (also in the loader). Ceiling 0.
with r as (
    select rule_id, cik, json_extract_string(parameter, '$.pattern') as pattern
        , from_json(json_extract(parameter, '$.parts'), '["VARCHAR"]') as parts
        , from_json(json_extract(parameter, '$.cases'), '["JSON"]') as cases
    from {{ ref('stg_reading_rule') }} where action = 'label_split'
)
, c as (
    select rule_id, cik, pattern, parts, unnest(cases) as one from r
)
, k as (
    select rule_id, cik, pattern, parts
        , json_extract_string(one, '$.label') as label
        , json_extract(one, '$.parts') as expected_parts
        , unnest(range(1, len(parts) + 1)) as idx
    from c
)
, g as (
    select k.*
        , parts[idx] as part
        , nullif({{ label_group('label', 'pattern', 'idx') }}, '') as got
        , json_extract_string(expected_parts, '$."' || parts[idx] || '"') as expected
    from k
)
select rule_id, cik, label, part, got, expected, 'part differs from the case' as problem
from g where got is distinct from expected
union all
select rule_id, cik, label, null, null, null, 'case does not fit the pattern'
from (select distinct rule_id, cik, label, pattern from k) where not regexp_full_match(label, pattern)
union all
select rule_id, cik, null, null, null, null, 'rule has no case' from r where cases is null or len(cases) = 0
