-- Text slice F task F1 (2026-12-10): the link, counted. Read only.
-- 1: markers per fund by place and how they resolve. 2: (position, footnote) pairs per fund by routes.
-- 3: per fund, pairs by routes for footnotes that are marked on at least one position row of the filing (so a footnote the
--    filer marks on a column header and tags to every position does not drown the comparison), by marker place.
select cik, mark_place, count(*) as marks, count(distinct accession) as filings
    , count(*) filter (where footnotes = 1) as one_footnote
    , count(*) filter (where footnotes = 0) as unresolved
    , count(*) filter (where footnotes > 1) as several
    , count(*) filter (where list_seq is null) as no_list
from int_footnote_mark group by 1, 2 order by 1, 2
;
select cik, count(*) as pairs
    , count(*) filter (where routes = 'both') as both
    , count(*) filter (where routes = 'marker_only' and footnote_is_tagged) as marker_only_tagged
    , count(*) filter (where routes = 'marker_only' and not footnote_is_tagged) as marker_only_untagged
    , count(*) filter (where routes = 'tag_only') as tag_only
from int_position_footnote group by 1 order by 1
;
with marked as (
    select distinct accession, footnote_key from int_position_footnote where by_marker
)
select l.cik, coalesce(l.marker_place, '(no marker on the row)') as marker_place
    , count(*) filter (where routes = 'both') as both
    , count(*) filter (where routes = 'marker_only') as marker_only
    , count(*) filter (where routes = 'tag_only') as tag_only
from int_position_footnote l
join marked m using (accession, footnote_key)
where l.footnote_is_tagged
group by 1, 2 order by 1, 2
