-- C10: the six class corrections rejected target_not_published: what the target is (scope, label), the correction's identifier text, and whether the same filing has a
-- PUBLISHED position with that identifier label (the correction may have been written for it; the identifier_native key lands on every position with the label).
select a.correction_id, a.field, a.accession, a.context_id, a.target_count, r.scope, r.is_published, sc.identifier
    , f.identifier_label
    , (select count(*) from int_context_feature f2 join int_row_corrected r2 on r2.accession = f2.accession and r2.context_id = f2.context_id
        where f2.accession = a.accession and f2.identifier_label = sc.identifier and r2.is_published) as published_with_same_label
from int_correction_class c
join int_correction_application a on a.correction_id = c.correction_id and a.accession = c.accession and a.context_id = c.context_id
join stg_correction sc on sc.correction_id = a.correction_id
join int_row_corrected r on r.accession = a.accession and r.context_id = a.context_id
left join int_context_feature f on f.accession = a.accession and f.context_id = a.context_id
where c.outcome_key = 'rejected|target_not_published'
order by 2, 3
