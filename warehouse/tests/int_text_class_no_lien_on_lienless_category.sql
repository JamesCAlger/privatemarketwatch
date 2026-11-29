-- Text slice C task C4: no lien is published on a category that takes none (seed class_category.takes_lien false) or on a position with
-- no category. Ceiling 0, error: a lien stated there is held (lien_without_debt), never published. Read side, after-corrections entry point
-- and the position model.
select r.accession, r.context_id, 'read' as basis
from {{ ref('int_text_class_read') }} r
join {{ ref('int_text_class_read') }} c on c.accession = r.accession and c.context_id = r.context_id and c.field = 'category'
left join {{ ref('class_category') }} s on s.value = c.value
where r.field = 'lien' and r.value is not null and not coalesce(s.takes_lien, false)
union all
select r.accession, r.context_id, 'corrected_page'
from {{ ref('int_class_corrected_page') }} r
join {{ ref('int_class_corrected_page') }} c on c.accession = r.accession and c.context_id = r.context_id and c.field = 'category'
left join {{ ref('class_category') }} s on s.value = c.value
where r.field = 'lien' and r.value is not null and not coalesce(s.takes_lien, false)
union all
select p.accession, p.context_id, 'position'
from {{ ref('int_text_class_position') }} p
left join {{ ref('class_category') }} s on s.value = p.category
where p.lien is not null and not coalesce(s.takes_lien, false)
