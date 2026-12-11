-- Text slice C task C3 (2026-11-29): the class vocabulary rules as typed columns. One row per class_text rule of a wrapper copy
-- (written by scripts/text/class_rules_to_wrappers.py from scripts/text/class_vocabulary.csv, loaded by the readings loader,
-- version 14, as stg_reading_rule rows whose parameter is canonical JSON). One row per rule: rule_id.
--
-- A rule maps one printed text of one fund, once, to the three class fields:
--   source           instrument_text (the published instrument text) or heading (a heading text above a published position)
--   text_key         the match key (macro class_text_key_instrument or class_text_key_heading). Matching is exact on the key,
--                    never a pattern: a new spelling is a new text and shows as unmapped
--   category, lien, instrument_type   a value of seed class_category / class_lien / class_type, or null (the text does not state it)
--   issuer_kind      null, or fund_vehicle: the text names a fund, joint venture or vehicle as the issuer (ruling 11, fix round 1);
--                    company is never stated by a text, it is the default applied later (task C4)
--   under_category   null, or the heading categories under which the rule fires (macro class_text_rule_fires)
--   states_no_class  true for a text deliberately mapped to nothing (note says why)
--   unsure_other     null, or the other candidate the mapper weighed (the owner's unsure list)
-- When this was written no model read positions through these rules; since task C4 the class models do (docs/MODEL_MAP.md). Mapping a text is a judgement from the printed text and the C2
-- definitions; it is not checked by a person and agreement with production is consistency, not correctness.
select
    rule_id
    , cik
    , json_extract_string(parameter, '$.source') as source
    , json_extract_string(parameter, '$.text') as text_key
    , json_extract_string(parameter, '$.text_printed') as text_printed
    , nullif(json_extract_string(parameter, '$.category'), '') as category
    , nullif(json_extract_string(parameter, '$.lien'), '') as lien
    , nullif(json_extract_string(parameter, '$.instrument_type'), '') as instrument_type
    , nullif(json_extract_string(parameter, '$.issuer_kind'), '') as issuer_kind
    , case when json_array_length(parameter, '$.under_category') > 0
        then cast(json_extract(parameter, '$.under_category') as varchar[]) end as under_category
    , cast(json_extract(parameter, '$.states_no_class') as boolean) as states_no_class
    , nullif(json_extract_string(parameter, '$.unsure_other'), '') as unsure_other
    , nullif(json_extract_string(parameter, '$.note'), '') as note
    , valid_from
    , valid_to
    , evidence
from {{ ref('stg_reading_rule') }}
where action = 'class_text'
