-- Text slice L task L2 fix round 2: per fund and rule format, published labels the rule's dates cover and the core texts it fits, summed over all quarters; and per fund the outcome counts. Read-only.
with rule as (
    select rule_id, cik, valid_from, valid_to, json_extract_string(parameter, '$.format') as fmt
        , json_extract_string(parameter, '$.pattern') as pattern
    from stg_reading_rule where action = 'label_split'
)
, lab as (
    select l.cik, l.report_date, l.core from int_label_read l
    join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
)
select right(l.cik, 4) || ' ' || r.fmt || ' covers ' || count(*) || ' fits ' || count(*) filter (where regexp_full_match(l.core, r.pattern)) as r
from lab l join rule r on r.cik = l.cik
    and (r.valid_from is null or l.report_date >= r.valid_from) and (r.valid_to is null or l.report_date <= r.valid_to)
group by l.cik, r.fmt order by l.cik, r.fmt
