-- Slice 6 S7 (2026-12-15), after the build: (1) coverage proof of baseline_label_split_no_fit (its condition restated: published labels
-- whose date a fund label_split rule covers and whose core no covering rule fits) against int_label_unparsed_detail rows of reason
-- no_fit (any suffix); (2) the new findings of the two new sources with their positions and size; (3) the rows of each new detail per
-- fund and reason. Read-only.
with rule as (
    select rule_id, cik, valid_from, valid_to, json_extract_string(parameter, '$.pattern') as pattern
    from main.stg_reading_rule where action = 'label_split'
)
, lab as (
    select r.cik, r.report_date, r.accession, r.context_id, r.core from main.int_label_read r
    join main.int_page_position pp on pp.accession = r.accession and pp.context_id = r.context_id and pp.is_published
)
, per as (
    select l.cik, l.accession, l.context_id
        , count(r.rule_id) as covering
        , count(r.rule_id) filter (where regexp_full_match(l.core, r.pattern)) as fits
    from lab l left join rule r on r.cik = l.cik
        and (r.valid_from is null or l.report_date >= r.valid_from) and (r.valid_to is null or l.report_date <= r.valid_to)
    group by 1, 2, 3
)
, nofit as (select * from per where covering > 0 and fits = 0)
select 'label_split_no_fit rows' as what, cast(count(*) as varchar) as detail
    , count(*) filter (where exists (select 1 from main.int_label_unparsed_detail d where d.accession = n.accession
                                     and d.context_id = n.context_id and d.unparsed_reason like 'no_fit%')) as n
from nofit n
union all
select 'new finding ' || f."check", f.cik || ' ' || coalesce(s.size_basis, '') || ' latest=' || coalesce(cast(s.latest_report_date as varchar), '')
       || ' fv_latest_m=' || coalesce(cast(round(s.fair_value_latest / 1e6, 1) as varchar), '-') || ' fv_all_m='
       || coalesce(cast(round(s.fair_value_all / 1e6, 1) as varchar), '-') || ' | ' || f.summary, s.positions
from main.ledger_finding f
join main.ledger_finding_size s on s.finding_id = f.finding_id
where f."check" in ('int_label_unparsed_finding', 'int_reference_rate_unread_finding')
order by 1, 2
