-- The footnote_status rules (text slice F task F2e, 2026-12-10) as typed columns: the wrapper copies' `reading_rules`
-- entries with action footnote_status (written by scripts/text/footnote_rules_to_wrappers.py from
-- scripts/text/footnote_rules.json, loaded by the readings loader as stg_reading_rule rows whose parameter is canonical
-- JSON). One row per rule: rule_id.
-- A rule says, for one fund, one wording family of footnotes (family_key: md5 of macro footnote_family) and a span of report
-- dates: the statuses the family gives (seed footnote_status; an empty list is a ruling that it gives none) and whom the
-- footnote is about (issuer, position, general, undecided). A rule is keyed on the wording, never on a footnote's number
-- or a row, so it holds in the next quarter until the wording changes.
-- grade: owner where the owner ruled it (draft_source owner_ruled); untested where it is a draft nobody has read.
select
    rule_id
    , cik
    , valid_from
    , valid_to
    , json_extract_string(parameter, '$.family_key') as family_key
    , json_extract_string(parameter, '$.example_text') as example_text
    , cast(json_extract(parameter, '$.statuses') as varchar[]) as statuses
    , json_extract_string(parameter, '$.about') as about
    , json_extract_string(parameter, '$.draft_source') as draft_source
    , case json_extract_string(parameter, '$.draft_source') when 'owner_ruled' then 'owner' else 'untested' end as grade
    , json_extract_string(parameter, '$.note') as note
from {{ ref('stg_reading_rule') }}
where action = 'footnote_status'
