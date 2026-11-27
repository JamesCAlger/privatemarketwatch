-- Text slice L task L2 baseline (2026-11-27): published labels whose date a fund's label_split rule covers but that no
-- covering rule fits (task L3 gives them the outcome unparsed). Listed here, not dropped and not given the default
-- reading. Ceiling set to the measured count, baseline_max.label_split_no_fit: 51 (per fund in the baseline doc;
-- one fund has none), detail in docs/baseline_text_label_2026-11-27.md section 2 (scripts/text/q_l2_no_fit.sql). A rise is a
-- new label shape, or a format change: look at it.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['label_split_no_fit']) }}
with rule as (
    select rule_id, cik, valid_from, valid_to, json_extract_string(parameter, '$.pattern') as pattern
    from {{ ref('stg_reading_rule') }} where action = 'label_split'
)
, lab as (
    select l.cik, l.report_date, l.accession, l.context_id, l.label from {{ ref('int_label') }} l
    join {{ ref('int_page_position') }} pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
)
, per as (
    select l.cik, l.accession, l.context_id, l.report_date, l.label
        , count(r.rule_id) as covering
        , count(r.rule_id) filter (where regexp_full_match(l.label, r.pattern)) as fits
    from lab l left join rule r on r.cik = l.cik
        and (r.valid_from is null or l.report_date >= r.valid_from) and (r.valid_to is null or l.report_date <= r.valid_to)
    group by 1, 2, 3, 4, 5
)
select cik, accession, context_id, report_date, label from per where covering > 0 and fits = 0
