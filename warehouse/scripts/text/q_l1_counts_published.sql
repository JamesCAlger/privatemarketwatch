-- Text slice L task L1, 2026-11-27: int_label on PUBLISHED positions (int_page_position is_published), per fund, to set
-- beside the baseline's measurements (positions 21,191 / 15,531 / 10,527 / 8,034 / 8,442; Apollo marker 7,737).
-- Read-only.
select right(l.cik, 4) as fund, count(*) as pos, count(l.affiliation_text) as aff, count(l.row_number) as rownum
    , count(l.marker_text) as mark, count(*) filter (where l.relabel_correction_id is not null) as relab
from int_label l join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id
where pp.is_published
group by 1 order by 1
