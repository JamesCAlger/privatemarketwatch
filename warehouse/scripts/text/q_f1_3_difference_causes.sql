-- Text slice F task F1 (2026-12-10): every link one route found and the other did not, by cause. Read only.
-- 1: pairs per fund, route and cause. 2: footnotes by where their number is printed (int_footnote_placement), tagged ones
-- that reach a published position only.
select cik, routes, coalesce(difference_cause, '-') as difference_cause, count(*) as pairs, count(distinct accession) as filings
from int_position_footnote group by 1, 2, 3 order by 1, 2, 4 desc
;
select cik, placement, count(*) as footnotes, count(distinct accession) as filings
    , count(*) filter (where tag_share >= 0.9) as tagged_to_90_pct_of_positions
    , count(*) filter (where is_tagged and tagged_positions > 0) as tagged_to_a_position
from int_footnote_placement
where marked_positions > 0 or tagged_positions > 0 or heading_rows > 0 or total_rows > 0 or header_tables > 0
group by 1, 2 order by 1, 3 desc
