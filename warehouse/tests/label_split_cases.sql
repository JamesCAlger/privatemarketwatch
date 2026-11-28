-- Text slice L task L2 fix round 1: the CUT of every label_split rule, not only its fit. Each rule carries `cases` in its
-- parameter (a core text and the text of every part its pattern names; a part the pattern leaves empty is not listed). The
-- loader checks them with Python re; this test checks them with DuckDB (RE2), the engine that runs: the label fits, and every
-- part the rule names equals the case's text. Core texts are what int_label_read hands the rule: the label with the row number,
-- affiliation segment and marker already cut out (controller ruling 13), so a held number such as "Pikes Peak CLO 3" is in the
-- issuer. A rule with a cut (parameter cut, ruling 22) has its issuer cut at the separator with the guard (macro label_dash_cut, the same\n-- as int_label_part) before the parts are compared, so its cases assert the cut and the refusals. A rule with no case fails here\n-- (also in the loader). Ceiling 0.
with r as (
    select rule_id, cik, json_extract_string(parameter, '$.pattern') as pattern
        , json_extract_string(parameter, '$.cut.separator') as cut_separator
        , json_extract_string(parameter, '$.cut.occurrence') as cut_occurrence
        , json_extract_string(parameter, '$.cut.instrument_words') as cut_words
        , json_extract_string(parameter, '$.cut.tail_is_name') as cut_tail_is_name
        , from_json(json_extract(parameter, '$.parts'), '["VARCHAR"]') as parts
        , from_json(json_extract(parameter, '$.cases'), '["JSON"]') as cases
    from {{ ref('stg_reading_rule') }} where action = 'label_split'
)
, c as (
    select rule_id, cik, pattern, parts, cut_separator, cut_occurrence, cut_words, cut_tail_is_name, unnest(cases) as one from r
)
, k as (
    select rule_id, cik, pattern, parts, cut_separator, cut_occurrence, cut_words, cut_tail_is_name
        , json_extract_string(one, '$.label') as label
        , json_extract(one, '$.parts') as expected_parts
        , unnest(range(1, len(parts) + 1)) as idx
    from c
)
, g0 as (
    select k.*
        , parts[idx] as part
        , nullif({{ label_group('label', 'pattern', 'idx') }}, '') as got
        , json_extract_string(expected_parts, '$."' || parts[idx] || '"') as expected
        , json_extract_string(expected_parts, '$.instrument_text') as expected_instrument
    from k
)

, g as (
    select * exclude (cut_head, cut_tail, txt)
        , case when part = 'issuer' and cut_separator is not null then cut_head else got end as got_final
        , cut_tail
    from ({{ label_dash_cut('(select *, got as txt from g0)') }})
)

select rule_id, cik, label, part, got_final as got, expected, 'part differs from the case' as problem
from g where got_final is distinct from expected
union all
select rule_id, cik, label, 'instrument_text', cut_tail, expected_instrument, 'cut instrument differs from the case'
from g where part = 'issuer' and cut_separator is not null and cut_tail is distinct from expected_instrument
union all
select rule_id, cik, label, null, null, null, 'case does not fit the pattern'
from (select distinct rule_id, cik, label, pattern from k) where not regexp_full_match(label, pattern)
union all
select rule_id, cik, null, null, null, null, 'rule has no case' from r where cases is null or len(cases) = 0
