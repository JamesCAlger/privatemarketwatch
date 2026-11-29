-- Text slice L task L1: every located part is where it says it is. substr(label, start, end - start + 1) equals the
-- located text (the affiliation text, the row number, the fund's marker phrase, case ignored), start and end are
-- inside the label, a part's columns are all present or all absent, and the row number and the affiliation segment do
-- not overlap. Ceiling 0: a part located by position is only useful if its position can be used to cut it out
-- (spec 19-T1; the label rebuilds from its parts in task L3).
with l as (
    select
        i.*
        , substr(i.label, i.affiliation_start, i.affiliation_end - i.affiliation_start + 1) as aff_cut
        , substr(i.label, i.row_number_start, i.row_number_end - i.row_number_start + 1) as num_cut
        , substr(i.label, i.marker_start, i.marker_end - i.marker_start + 1) as marker_cut
        , r.phrase
    from {{ ref('int_label') }} i
    left join (
        select rule_id, json_extract_string(parameter, '$.phrase') as phrase from {{ ref('stg_reading_rule') }}
        where action = 'label_marker'
    ) r on r.rule_id = i.marker_rule_id
)

select accession, context_id, label, 'affiliation text is not at its position' as problem
from l where affiliation_text is not null and aff_cut is distinct from affiliation_text
union all
select accession, context_id, label, 'row number is not at its position'
from l where row_number is not null and num_cut is distinct from row_number
union all
select accession, context_id, label, 'marker is not at its position'
from l where marker_text is not null and lower(marker_cut) is distinct from lower(phrase)
union all
select accession, context_id, label, 'start or end outside the label'
from l
where (affiliation_text is not null and (affiliation_start < 1 or affiliation_end > length(label)))
   or (row_number is not null and (row_number_start < 1 or row_number_end > length(label)))
   or (marker_text is not null and (marker_start < 1 or marker_end > length(label)))
union all
select accession, context_id, label, 'part columns not all present or all absent'
from l
where (affiliation_text is null) <> (affiliation_start is null) or (affiliation_text is null) <> (affiliation_end is null)
   or (affiliation_text is null) <> (affiliation_rule_id is null) or (affiliation_text is null) <> (affiliation_grade is null)
   or (row_number is null) <> (row_number_start is null) or (row_number is null) <> (row_number_end is null)
   or (row_number is null) <> (row_number_rule_id is null) or (row_number is null) <> (row_number_grade is null)
   or (marker_text is null) <> (marker_start is null) or (marker_text is null) <> (marker_end is null)
   or (marker_text is null) <> (marker_rule_id is null) or (marker_text is null) <> (marker_grade is null)
union all
select accession, context_id, label, 'row number overlaps the affiliation segment'
from l
where row_number is not null and affiliation_text is not null
  and not (row_number_end < affiliation_start or row_number_start > affiliation_end)
union all
select accession, context_id, label, 'row number held and taken at once'
from l where row_number_held is not null and row_number is not null
