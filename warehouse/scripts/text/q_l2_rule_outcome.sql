-- Text slice L task L2, 2026-11-27 (fix round 1: on the core text, ruling 13): per fund, the published labels by how many label_split rules cover their date
-- (cover) and how many of those fit. none_covered take the global default rule (seed label_split_default). Read-only.
with rule as (
    select rule_id, cik, valid_from, valid_to, json_extract_string(parameter, '$.pattern') as pattern
    from stg_reading_rule where action = 'label_split'
)
, lab as (
    select l.cik, l.report_date, l.accession, l.context_id, l.core as label from int_label_read l
    join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
)
, per as (
    select l.cik, l.accession, l.context_id, l.report_date
        , count(r.rule_id) as covering
        , count(r.rule_id) filter (where regexp_full_match(l.label, r.pattern)) as fits
    from lab l left join rule r on r.cik = l.cik
        and (r.valid_from is null or l.report_date >= r.valid_from) and (r.valid_to is null or l.report_date <= r.valid_to)
    group by 1, 2, 3, 4
)
select right(cik, 4) || ' labels ' || count(*)
    || ' none_covered ' || count(*) filter (where covering = 0)
    || ' fit_one ' || count(*) filter (where covering > 0 and fits = 1)
    || ' fit_two_plus ' || count(*) filter (where fits > 1)
    || ' covered_no_fit ' || count(*) filter (where covering > 0 and fits = 0) as r
from per group by cik order by cik
