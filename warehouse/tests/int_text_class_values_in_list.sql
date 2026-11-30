-- Text slice C task C4: every published class value is in its list: category in seed class_category, lien in class_lien, instrument_type in
-- class_type, issuer_kind fund_vehicle. Ceiling 0, error. Read side and after-corrections entry point.
with v as (
    select accession, context_id, field, value, 'read' as basis from {{ ref('int_text_class_read') }} where value is not null
    union all
    select accession, context_id, field, value, 'corrected_page' from {{ ref('int_class_corrected_page') }} where value is not null
)
select v.*
from v
where not (
    (v.field = 'category' and v.value in (select value from {{ ref('class_category') }}))
    or (v.field = 'lien' and v.value in (select value from {{ ref('class_lien') }}))
    or (v.field = 'instrument_type' and v.value in (select value from {{ ref('class_type') }}))
    or (v.field = 'issuer_kind' and v.value = 'fund_vehicle')
)
