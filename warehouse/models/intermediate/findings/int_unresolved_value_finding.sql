-- Slice 6 S5 (2026-12-14; plan S5, spec 2.3 "Groups" and "Dispositions"): one finding per (fund, field, reason) over
-- int_unresolved_value_detail. One row per finding_id. Listed in macro ledger_finding_sources.
--
-- finding_id   the first 16 hex characters of md5('unresolved_value' | cik | field | reason_id). No position, count or date enters it.
-- seen         reason_id and reason_version only (no reason has parameters today). A disposition is recorded against the group and
--              holds for whichever rows fit the reason today: a new row that fits is covered with no review; a row that stops fitting
--              leaves the group. It reopens only when the reason's definition changes (its version in seed unresolved_reason).
--              Positions and fair value are size, shown and never in seen (spec 2.3, "How this uses the existing ledger").
-- reason_kind  owner, fix_only, disposable or disposable_citation (seed)
-- positions    distinct positions; first_report_date, latest_report_date the range of the rows
-- fair_value_latest  fair value of the finding's positions on the latest report date on which it has a row
-- fair_value_all     fair value of its positions summed over every report date
-- example      the latest row: accession and context
-- Reads int_unresolved_value_detail only.
with latest as (
    select cik, field, reason_id, max(report_date) as latest_report_date
    from {{ ref('int_unresolved_value_detail') }}
    group by all
)

select
    left(md5('unresolved_value|' || d.cik || '|' || d.field || '|' || d.reason_id), 16) as finding_id
    , d.cik
    , d.field
    , d.reason_id
    , cast(any_value(d.version) as varchar) as reason_version
    , any_value(d.kind) as reason_kind
    , count(*) as positions
    , min(d.report_date) as first_report_date
    , any_value(l.latest_report_date) as latest_report_date
    , coalesce(sum(d.fair_value) filter (where d.report_date = l.latest_report_date), 0) as fair_value_latest
    , coalesce(sum(d.fair_value), 0) as fair_value_all
    , max_by(d.accession || ' ' || d.context_id, cast(d.report_date as varchar) || '|' || d.accession || '|' || d.context_id)
        as example
from {{ ref('int_unresolved_value_detail') }} d
join latest l on l.cik = d.cik and l.field = d.field and l.reason_id = d.reason_id
group by d.cik, d.field, d.reason_id
