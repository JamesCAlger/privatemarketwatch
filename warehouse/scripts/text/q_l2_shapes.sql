-- Text slice L task L2, 2026-11-27: the label formats of published positions, per fund and quarter, to date the
-- label_split rules from the data. pipes = number of '|' in the label; aff = a trailing pipe segment naming an
-- affiliation (int_label.affiliation_text); dash = the label holds ' - '; comma = it holds a comma; marker = the
-- Apollo phrase Investment Type. Read-only.
select right(l.cik, 4) as fund, l.report_date
    , count(*) as labels
    , count(*) filter (where length(l.label) - length(replace(l.label, '|', '')) = 0) as pipes0
    , count(*) filter (where length(l.label) - length(replace(l.label, '|', '')) = 1) as pipes1
    , count(*) filter (where length(l.label) - length(replace(l.label, '|', '')) = 2) as pipes2
    , count(*) filter (where length(l.label) - length(replace(l.label, '|', '')) >= 3) as pipes3p
    , count(*) filter (where l.affiliation_text is not null) as aff
    , count(*) filter (where l.label like '% - %') as dash
    , count(*) filter (where l.label like '%,%') as comma
    , count(*) filter (where l.marker_text is not null) as marker
from int_label l
join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
group by 1, 2 order by 1, 2
