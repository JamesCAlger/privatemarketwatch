-- The link between a published position and a printed footnote, by the two routes the filer writes separately (text slice
-- F task F1, 2026-12-10). One row per (accession, context_id, footnote_key).
--
-- by_marker  the position's row prints the footnote's number (int_footnote_mark), resolved in the footnote list that
--            follows the position's table. marker_place: the strongest place the marker was read at, in the order
--            own_cell, end_of_cell, inside_cell, issuer_row.
-- by_tag     the filer links a tagged value of the position to the footnote (stg_filed_fact_footnote: the fact's context
--            is the position's context). An untagged footnote can never be by_tag.
-- routes     both, marker_only, tag_only.
-- grade      checked    both routes name the footnote
--            untested   one route does
-- The link holds no status and no meaning: what a footnote says is task F2. A footnote marked on a column header is
-- tagged by the filer to every position and shows here as tag_only; whether it is a status is decided by where its
-- number is printed (int_footnote_placement), not here.
-- All clear is not all correct: a filer who marks the wrong row is read faithfully, and the same mistake in both routes
-- does not show.
with pos as (
    select accession, context_id, cik, report_date
    from {{ ref('int_page_position') }}
    where is_published
)

, by_marker as (
    select
        m.accession, m.context_id, f.footnote_key
        , arg_min(m.mark_place, case m.mark_place when 'own_cell' then 1 when 'end_of_cell' then 2 when 'inside_cell' then 3 else 4 end)
            as marker_place
        , min(m.label) as label
    from {{ ref('int_footnote_mark') }} m
    join {{ ref('int_footnote_printed') }} f
        on f.accession = m.accession and f.list_seq = m.list_seq and f.label = m.label
    group by 1, 2, 3
)

, by_tag as (
    select distinct p.accession, p.context_id, ff.footnote_id as footnote_key
    from {{ ref('stg_filed_fact_footnote') }} ff
    join {{ ref('stg_filed_fact') }} fa on fa.accession = ff.accession and fa.fact_id = ff.fact_id
    join pos p on p.accession = fa.accession and p.context_id = fa.context_id
)

, joined as (
    select
        coalesce(m.accession, t.accession) as accession
        , coalesce(m.context_id, t.context_id) as context_id
        , coalesce(m.footnote_key, t.footnote_key) as footnote_key
        , m.footnote_key is not null as by_marker
        , t.footnote_key is not null as by_tag
        , m.marker_place
        , m.label as marker_label
    from by_marker m
    full join by_tag t on t.accession = m.accession and t.context_id = m.context_id and t.footnote_key = m.footnote_key
)

select
    j.accession
    , j.context_id
    , j.footnote_key
    , p.cik
    , p.report_date
    , j.by_marker
    , j.by_tag
    , case when j.by_marker and j.by_tag then 'both' when j.by_marker then 'marker_only' else 'tag_only' end as routes
    , j.marker_place
    , j.marker_label
    , f.label as footnote_label
    , f.footnote_id is not null as footnote_is_tagged
    , case when j.by_marker and j.by_tag then 'checked' else 'untested' end as grade
from joined j
join pos p on p.accession = j.accession and p.context_id = j.context_id
left join {{ ref('int_footnote_printed') }} f on f.accession = j.accession and f.footnote_key = j.footnote_key
