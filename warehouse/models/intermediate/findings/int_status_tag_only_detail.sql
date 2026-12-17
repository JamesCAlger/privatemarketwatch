-- Slice 6 S10 (2026-12-15; plan S10, slice F leftovers): one row per published position and footnote status that only the filer's tag
-- supports (int_position_status_tag_only: the footnote's number is not printed on the position's row, though it is printed on other
-- rows; owner ruling 2026-12-11, J6 reversed, gives no status for these). The rows behind int_status_tag_only_finding.
--   group_id      the status code (seed check_group, check status_tag_only)
--   fair_value    the warehouse's own final fair value of the position (int_observation), for the finding's size
-- No footnote logic is added here: the list is int_position_status_tag_only's. Reads it and int_observation only.
select
    t.accession
    , t.context_id
    , t.cik
    , t.report_date
    , t.status_code as group_id
    , t.footnote_keys
    , t.difference_cause
    , o.fair_value
    , t.status_code || ' by tag only | footnotes ' || array_to_string(t.footnote_keys, ',') || ' | ' || coalesce(o.issuer, '')
      || ' | ' || coalesce(o.instrument_text, '') || ' | ' || t.accession || ' ' || t.context_id as example
from {{ ref('int_position_status_tag_only') }} t
left join {{ ref('int_observation') }} o on o.accession = t.accession and o.context_id = t.context_id
where t.status_code <> 'undrawn'  -- always given together with unfunded, which lists the same rows
