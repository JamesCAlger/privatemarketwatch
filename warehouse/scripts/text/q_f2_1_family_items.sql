-- Text slice F task F2c (2026-12-10): the wording families a status rule is needed for, one row per (fund, family). Read only.
-- A family is listed when one of its footnotes reaches a published position by either route (int_position_footnote), or is
-- read as about the whole schedule or a section (int_footnote_scope). Footnotes that only explain a column, and footnotes of
-- other tables, are not listed: they give no position a status.
-- text: the family's wording in the fund's latest filing that has it. Only item_id and text are sent to a model.
with linked as (
    select accession, footnote_key
        , count(*) filter (where by_marker) as marker_links
        , count(*) filter (where by_tag) as tag_links
        , count(*) filter (where marker_place = 'issuer_row' or marker_place = 'end_of_cell') as name_cell_links
        , count(*) filter (where marker_place = 'own_cell') as marker_column_links
    from int_position_footnote group by 1, 2
)

, fn as (
    select f.cik, f.accession, f.footnote_key, f.report_date, f.family_key, f.text, f.footnote_id is not null as is_tagged
        , s.scope, coalesce(l.marker_links, 0) as marker_links, coalesce(l.tag_links, 0) as tag_links
        , coalesce(l.name_cell_links, 0) as name_cell_links, coalesce(l.marker_column_links, 0) as marker_column_links
    from int_footnote_printed f
    join int_footnote_scope s using (accession, footnote_key)
    left join linked l using (accession, footnote_key)
    where f.cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
      and (l.footnote_key is not null or s.scope in ('whole_schedule', 'section'))
      and s.scope <> 'explanation'
)

select
    'F' || substr(cik, 6) || '-' || substr(family_key, 1, 10) as item_id
    , cik
    , family_key
    , count(distinct accession) as filings
    , min(report_date) as first_report_date
    , max(report_date) as last_report_date
    , string_agg(distinct scope, ', ' order by scope) as scopes
    , bool_or(is_tagged) as tagged_in_some_filing
    , sum(marker_links) as marker_links
    , sum(tag_links) as tag_links
    , sum(name_cell_links) as name_cell_links
    , sum(marker_column_links) as marker_column_links
    -- the latest filing's wording; where the family is printed more than once there (two periods), the greatest text, so the choice is stable
    , arg_max(text, cast(report_date as varchar) || '|' || text) as text
from fn
group by cik, family_key
order by cik, item_id
