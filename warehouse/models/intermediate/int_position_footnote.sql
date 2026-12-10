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
-- difference_cause  for a link only one route found, why, a closed list (null where routes is both). Tried in this order.
--   tag_only:
--     footnote_of_another_list        the footnote belongs to another footnote list than the one of the position's table: a
--                                     comparative-period schedule's note whose tag also reaches a current position (task
--                                     F2f). Not a link to rely on: the note is about another period.
--     footnote_not_marked_on_rows     the footnote's number is printed on no position row of the filing: on a column header,
--                                     a heading, a total row, or nowhere in the schedule (int_footnote_placement.placement)
--     tagged_to_whole_schedule        the filer tags the footnote to 90 pct or more of the list's positions and prints its
--                                     number on some of them only ('unless otherwise noted' notes)
--     neighbour_row                   the same footnote is marker_only on a position printed one to three rows away: the tag
--                                     and the marker may sit on neighbouring rows of one investment
--     tag_without_marker              none of the above: the filer tags the position and prints no such number on its row
--   marker_only:
--     untagged_footnote               the footnote has no tag at all; the marker is the only route there can be
--     issuer_row_marker               the number is printed on the issuer's row above, not on the position's own row
--     footnote_tags_reach_no_position the footnote is tagged, but to no published position of the filing
--     neighbour_row                   as above, the other way round
--     marker_without_tag              none of the above: the row prints the number and no tagged value of the position
--                                     is linked to the footnote
--   The last cause of each route is a difference inside the filing between what is printed and what is tagged; both reads were
--   checked against the cells and the tag links (docs/baseline_text_footnote_link_f1_2026-12-10.md). Which of the two the
--   filer meant is not known.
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

, placed as (
    select j.*, pp.row_index, tl.list_seq as position_list_seq
    from joined j
    left join {{ ref('int_page_position') }} pp on pp.accession = j.accession and pp.context_id = j.context_id
    left join {{ ref('int_footnote_table_list') }} tl on tl.accession = pp.accession and tl.table_index = pp.table_index
)

, neighbour as (
    select distinct a.accession, a.context_id, a.footnote_key
    from placed a
    join placed b
        on b.accession = a.accession and b.footnote_key = a.footnote_key
        and b.by_marker <> a.by_marker and b.by_tag <> a.by_tag
        and abs(b.row_index - a.row_index) between 1 and 3
    where not (a.by_marker and a.by_tag) and not (b.by_marker and b.by_tag)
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
    , case
        when j.by_marker and j.by_tag then null
        when j.by_tag and f.list_seq is distinct from j.position_list_seq and j.position_list_seq is not null
            then 'footnote_of_another_list'
        when j.by_tag and pl.placement is distinct from 'position_rows' then 'footnote_not_marked_on_rows'
        when j.by_tag and pl.tag_share >= 0.9 then 'tagged_to_whole_schedule'
        when j.by_tag and nb.footnote_key is not null then 'neighbour_row'
        when j.by_tag then 'tag_without_marker'
        when f.footnote_id is null then 'untagged_footnote'
        when j.marker_place = 'issuer_row' then 'issuer_row_marker'
        when coalesce(pl.tagged_positions, 0) = 0 then 'footnote_tags_reach_no_position'
        when nb.footnote_key is not null then 'neighbour_row'
        else 'marker_without_tag'
    end as difference_cause
from placed j
join pos p on p.accession = j.accession and p.context_id = j.context_id
left join {{ ref('int_footnote_printed') }} f on f.accession = j.accession and f.footnote_key = j.footnote_key
left join {{ ref('int_footnote_placement') }} pl on pl.accession = j.accession and pl.footnote_key = j.footnote_key
left join neighbour nb on nb.accession = j.accession and nb.context_id = j.context_id and nb.footnote_key = j.footnote_key
