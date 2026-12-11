-- The warehouse's non-accrual read against production's (text slice F task F5, 2026-12-10). One row per published
-- position of the warehouse (int_position_nonaccrual): (accession, context_id). A comparison, not a mart: nothing reads it
-- but tests and queries.
-- Production: stg_holdings.nonaccrual_status of the row with the same accession and context id (production's
-- src_context_id): 'nonaccrual' or 'unknown'. Production reads the filer's tag links; it has no printed-marker route and no
-- 'accruing'.
-- agreement, a closed list:
--   both_nonaccrual       both say non-accrual
--   neither               neither does (the warehouse says accruing or unknown, production unknown)
--   warehouse_only        the warehouse says non-accrual and production does not
--   production_only       production says non-accrual and the warehouse does not
--   not_in_production     production has no row for the position (a quarter production has not built, or a position it
--                         does not publish)
-- cause, for warehouse_only and production_only (null otherwise):
--   marker_without_tag    the warehouse found the footnote by the printed marker only; production reads tags
--   tag_without_marker    production_only: the filer tags the position to the non-accrual footnote and prints no such
--                         marker on its row; the warehouse gives no status by tag alone (owner ruling 2026-12-11,
--                         int_position_status_tag_only)
--   not_yet_explained     anything else; under a ceiling
-- Agreement with production is consistency, not correctness: both read the same footnotes. The check that is independent of
-- both is the fund's own stated total (int_position_status_check).
with production as (
    select accession_number as accession, src_context_id as context_id, max(nonaccrual_status) as production_status
    from {{ ref('stg_holdings') }}
    where src_context_id is not null
    group by 1, 2
)

select
    w.accession
    , w.context_id
    , w.cik
    , w.report_date
    , w.nonaccrual_status as warehouse_status
    , w.routes
    , w.grade
    , p.production_status
    , case
        when p.context_id is null then 'not_in_production'
        when w.nonaccrual_status = 'nonaccrual' and p.production_status = 'nonaccrual' then 'both_nonaccrual'
        when w.nonaccrual_status = 'nonaccrual' then 'warehouse_only'
        when p.production_status = 'nonaccrual' then 'production_only'
        else 'neither'
    end as agreement
    , case
        when p.context_id is null then null
        when w.nonaccrual_status = 'nonaccrual' and p.production_status is distinct from 'nonaccrual'
            then case when w.routes = 'marker_only' then 'marker_without_tag' else 'not_yet_explained' end
        when w.nonaccrual_status <> 'nonaccrual' and p.production_status = 'nonaccrual'
            then case when t.context_id is not null then 'tag_without_marker' else 'not_yet_explained' end
    end as cause
from {{ ref('int_position_nonaccrual') }} w
left join production p on p.accession = w.accession and p.context_id = w.context_id
left join {{ ref('int_position_status_tag_only') }} t
    on t.accession = w.accession and t.context_id = w.context_id and t.status_code = 'nonaccrual'
