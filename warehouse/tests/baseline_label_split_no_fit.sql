-- Text slice L task L2 baseline (2026-11-27): published labels whose date a fund's label_split rule covers but whose
-- core text (the label with the row number, affiliation segment and marker cut out; ruling 13) no covering rule fits
-- (task L3 gives them the outcome unparsed). Listed here, not dropped and not given the default reading. Ceiling
-- baseline_max.label_split_no_fit, set to the measured count (per fund in docs/baseline_text_label_2026-11-27.md section
-- 2, scripts/text/q_l2_no_fit.sql). A rise is a new label shape, or a format change: look at it.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['label_split_no_fit']) }}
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
select cik, accession, context_id, report_date, label, core from per where covering > 0 and fits = 0
