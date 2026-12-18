-- Decides which row each loaded correction acts on (slice 5 Task 3; spec intermediate_spine.md 6.5). One row per
-- (correction_id, target accession, target context_id); a correction with no target has one row with context_id null.
-- Nothing is applied here.
--
-- Key resolution, the first route that holds (key_resolution):
--   context            the correction names a context id (row store by context, wrapper entries, agent add_row): that
--                      context, when the filed layer has it; otherwise not_found
--   identifier_native  the correction names identifier text (row_corrections.csv): every position of the same filing
--                      whose identifier label (int_context_feature.identifier_label) equals the text. A text matching
--                      several positions acts on each (production sets every matching row), target_count says how many
--   not_found          none of the above (slice 7: a correction can no longer find its row through production; the old routes
--                      row_id and production_bridge are gone. One correction that names two rows in production stays unkeyed)
-- Both routes also need the filing to be the correction's own fund's (int_source_row.cik = the correction's cik): a
-- correction in one fund's file that names another fund's filing is not_found (PR 42 review; none in the data).
-- target_role is the context's role in int_source_row (null when there is no target). report_date is the
-- correction's, or the target's when the store gives none (wrapper entries). layer_field and step come from seed
-- correction_field (the row whose store_pattern matches the store).
with correction as (
    select
        c.correction_id
        , c.store
        , c.kind
        , c.cik
        , c.accession
        , c.context_id
        , c.identifier
        , c.field
        , c.report_date
        , nullif(m.layer_field, '') as layer_field
        , m.step
    from {{ ref('stg_correction') }} c
    left join {{ ref('correction_field') }} m
        on m.correction_field = c.field and regexp_full_match(c.store, m.store_pattern)
)

, by_context as (
    select c.correction_id, c.accession, c.context_id, 'context' as key_resolution, 1 as target_count
    from correction c
    semi join {{ ref('int_source_row') }} s
        on s.accession = c.accession and s.context_id = c.context_id and s.cik = c.cik
    where c.context_id is not null
)

, by_identifier as (
    select * from correction where context_id is null and identifier is not null
)

, native as (
    select
        i.correction_id
        , i.accession
        , s.context_id
        , 'identifier_native' as key_resolution
        , count(*) over (partition by i.correction_id) as target_count
    from by_identifier i
    join {{ ref('int_context_feature') }} f on f.accession = i.accession and f.identifier_label = i.identifier
    join {{ ref('int_source_row') }} s
        on s.accession = f.accession and s.context_id = f.context_id and s.role = 'position' and s.cik = i.cik
)

, resolved as (
    select * from by_context
    union all
    select * from native
)

, targeted as (
    select
        c.correction_id
        , c.store
        , c.kind
        , c.cik
        , coalesce(r.accession, c.accession) as accession
        , r.context_id
        , c.field
        , c.layer_field
        , c.step
        , coalesce(r.key_resolution, 'not_found') as key_resolution
        , coalesce(r.target_count, 0) as target_count
        , c.report_date as correction_report_date
    from correction c
    left join resolved r on r.correction_id = c.correction_id
)

select
    t.correction_id
    , t.store
    , t.kind
    , t.cik
    , t.accession
    , t.context_id
    , t.field
    , t.layer_field
    , t.step
    , t.key_resolution
    , t.target_count
    , s.role as target_role
    , coalesce(t.correction_report_date, s.report_date) as report_date
from targeted t
left join {{ ref('int_source_row') }} s on s.accession = t.accession and s.context_id = t.context_id
