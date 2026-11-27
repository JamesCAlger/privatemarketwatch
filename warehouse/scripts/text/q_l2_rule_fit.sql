-- Text slice L task L2, 2026-11-27 (fix round 1: on the core text, ruling 13): per fund, quarter and label_split rule (format), how many published labels the
-- rule's dates cover and how many of those its pattern fits in full. Reads the loaded rules (stg_reading_rule), so run
-- load_readings.ps1 after any change to a wrapper copy. Read-only.
with rule as (
    select rule_id, cik, valid_from, valid_to, json_extract_string(parameter, '$.format') as fmt
        , json_extract_string(parameter, '$.pattern') as pattern
    from stg_reading_rule where action = 'label_split'
)
, lab as (
    select l.cik, l.report_date, l.core as label from int_label_read l
    join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
)
select right(l.cik, 4) || ' ' || r.fmt || ' ' || l.report_date || ' covered ' || count(*)
    || ' fit ' || count(*) filter (where regexp_full_match(l.label, r.pattern)) as r
from lab l join rule r on r.cik = l.cik
    and (r.valid_from is null or l.report_date >= r.valid_from) and (r.valid_to is null or l.report_date <= r.valid_to)
group by l.cik, r.fmt, l.report_date order by l.cik, r.fmt, l.report_date
