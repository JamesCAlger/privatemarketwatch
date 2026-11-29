-- Text slice L measurement 3, 2026-11-26: shape of Apollo's label patterns in the wrapper copy (read from the JSON file,
-- not from a model: the loader does not load these keys). Read-only.
with w as (select content from read_text('wrappers/0001837532.json'))
select length(json_extract_string(content, '$.dispatch.issuer_name_strip_re')) as strip_len
    , len(string_split(json_extract_string(content, '$.dispatch.issuer_name_strip_re'), '|^')) as strip_alts
    , right(json_extract_string(content, '$.dispatch.issuer_name_strip_re'), 120) as strip_tail
    , right(json_extract_string(content, '$.dispatch.industry_from_identifier_re'), 200) as ind_tail
    , length(json_extract_string(content, '$.dispatch.industry_from_identifier_re')) as ind_len
from w
