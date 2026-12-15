-- Slice 6 S5 (2026-12-14; design note Part C, owner rulings 2026-12-14): one finding per (fund, field, group) over
-- int_absent_rate_detail: drawn loans with no all-in rate or no spread, grouped by what the page and the read show. A fix_only group
-- closes when the value is read; a disposable group (nothing printed) is a claim about the filing that is validated against the page
-- before it closes (owner ruling after S0). One row per finding_id. Listed in macro ledger_finding_sources.
--
-- finding_id   the first 16 hex characters of md5('absent_rate' | cik | field | group_id). No position, count or date enters it.
-- seen         group_id and group_version (seed absent_rate_group.version): a disposition holds for whichever rows fit the group
--              today, and reopens when the group's definition changes. Positions and fair value are size, never in seen.
-- group_kind   fix_only or disposable (seed)
-- positions, first_report_date, latest_report_date, fair_value_latest, fair_value_all, example: as int_unresolved_value_finding
-- Reads int_absent_rate_detail only.
with latest as (
    select cik, field, group_id, max(report_date) as latest_report_date
    from {{ ref('int_absent_rate_detail') }}
    group by all
)

select
    left(md5('absent_rate|' || d.cik || '|' || d.field || '|' || d.group_id), 16) as finding_id
    , d.cik
    , d.field
    , d.group_id
    , cast(any_value(d.version) as varchar) as group_version
    , any_value(d.kind) as group_kind
    , count(*) as positions
    , min(d.report_date) as first_report_date
    , any_value(l.latest_report_date) as latest_report_date
    , coalesce(sum(d.fair_value) filter (where d.report_date = l.latest_report_date), 0) as fair_value_latest
    , coalesce(sum(d.fair_value), 0) as fair_value_all
    , max_by(d.accession || ' ' || d.context_id || ' "' || coalesce(d.rate_text, '') || '"'
             , cast(d.report_date as varchar) || '|' || d.accession || '|' || d.context_id) as example
from {{ ref('int_absent_rate_detail') }} d
join latest l on l.cik = d.cik and l.field = d.field and l.group_id = d.group_id
group by d.cik, d.field, d.group_id
