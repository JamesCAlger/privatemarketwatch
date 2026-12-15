-- Text slice L task L2: every label of a published position has exactly one label_split rule after the priority
-- (controller ruling 1). A fund's rules cover a label by DATE (valid_from, valid_to against the filing's period end;
-- the format is the rule's, and a fund's formats may overlap in time). A rule is matched to the label's CORE text (the
-- label with the row number, affiliation segment and marker cut out by int_label; controller ruling 13), as int_label_read
-- reads it. Where at least one fund rule covers the date, the core may fit only one of them: two fits is a failure here.
-- A label a fund rule covers but no rule fits is NOT a failure: it is counted and listed by baseline_label_split_no_fit
-- (task L3 gives it the outcome unparsed). Slice 6 S7 (2026-12-15): that test is deleted; the labels are rows of the ledger
-- finding int_label_unparsed_finding (reason no_fit). Where no fund rule covers the date, the global default (seed
-- label_split_default) applies and must fit exactly once.
-- Ceiling 0: a label with two readings, or none, would be cut by whichever rule a later model happened to read first.
with rule as (
    select rule_id, cik, valid_from, valid_to, json_extract_string(parameter, '$.pattern') as pattern
    from {{ ref('stg_reading_rule') }} where action = 'label_split'
)
, lab as (
    select r.cik, r.report_date, r.accession, r.context_id, r.label, r.core from {{ ref('int_label_read') }} r
    join {{ ref('int_page_position') }} pp on pp.accession = r.accession and pp.context_id = r.context_id and pp.is_published
)
, per as (
    select l.cik, l.accession, l.context_id, l.report_date, l.label, l.core
        , count(r.rule_id) as covering
        , count(r.rule_id) filter (where regexp_full_match(l.core, r.pattern)) as fits
    from lab l left join rule r on r.cik = l.cik
        and (r.valid_from is null or l.report_date >= r.valid_from) and (r.valid_to is null or l.report_date <= r.valid_to)
    group by 1, 2, 3, 4, 5, 6
)
select p.cik, p.accession, p.context_id, p.report_date, p.label, p.core, p.covering, p.fits
    , case when p.fits > 1 then 'fits two fund rules' else 'default does not fit exactly once' end as problem
from per p
where p.fits > 1
   or (p.covering = 0
       and (select count(*) from {{ ref('label_split_default') }} d where regexp_full_match(p.core, d.pattern)) <> 1)
