-- Text slice L task L5 fix round 1 item 3: the plan's 646 recomputed on today's page values. The plan's measure (q_l0_constraints.sql): the
-- printed issuer, lowercased and stripped to letters and digits, is NOT a substring of the whole label (stripped the same way), all
-- quarters. Here: page issuer of int_text_name_read (source page) against the label as filed and against the label after relabels.
-- Also the L5 figure different + page_longer. Read-only.
select right(r.cik, 4) as fund
    , count(*) filter (where not contains(lower(regexp_replace(l.label_filed, '[^A-Za-z0-9]', '', 'g')), lower(regexp_replace(r.value, '[^A-Za-z0-9]', '', 'g')))) as plan_measure_label_as_filed
    , count(*) filter (where not contains(lower(regexp_replace(l.label, '[^A-Za-z0-9]', '', 'g')), lower(regexp_replace(r.value, '[^A-Za-z0-9]', '', 'g')))) as plan_measure_label_relabelled
    , count(*) filter (where r.difference_kind in ('different', 'page_longer')) as l5_different_plus_page_longer
    , count(*) filter (where r.difference_kind = 'different') as l5_different
    , count(*) filter (where r.status = 'differ') as l5_all_differ
from int_text_name_read r
join int_label l on l.accession = r.accession and l.context_id = r.context_id
where r.part = 'issuer' and r.source = 'page' and r.is_published
group by 1 order by 1
