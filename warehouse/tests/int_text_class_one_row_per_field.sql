-- Text slice C task C4: one row per position and field (category, lien, instrument_type, issuer_kind) in the read and in the
-- after-corrections entry point, each position with all four fields; one row per position in int_text_class_position. Ceiling 0, error.
with r as (
    select accession, context_id, field, 'read' as basis from {{ ref('int_text_class_read') }}
    union all
    select accession, context_id, field, 'corrected_page' from {{ ref('int_class_corrected_page') }}
)
select accession, context_id, basis, 'field twice' as problem from r group by accession, context_id, field, basis having count(*) > 1
union all
select accession, context_id, basis, 'not four fields' from r group by accession, context_id, basis having count(distinct field) <> 4
union all
select accession, context_id, 'position', 'position twice' from {{ ref('int_text_class_position') }}
group by accession, context_id having count(*) > 1
