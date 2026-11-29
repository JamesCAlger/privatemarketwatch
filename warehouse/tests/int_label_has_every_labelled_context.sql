-- Text slice L task L1: int_label holds a row for every context that has an identifier label, and for no other, and
-- its label_filed is that label. Ceiling 0: a context missing from here would have no label parts, whatever its
-- page says.
select 'label missing' as problem, f.accession, f.context_id
from {{ ref('int_context_feature') }} f
anti join {{ ref('int_label') }} l on l.accession = f.accession and l.context_id = f.context_id
where f.identifier_label is not null
union all
select 'label row without a label', l.accession, l.context_id
from {{ ref('int_label') }} l
anti join (
    select accession, context_id from {{ ref('int_context_feature') }} where identifier_label is not null
) f on f.accession = l.accession and f.context_id = l.context_id
union all
select 'label_filed differs from the filed label', l.accession, l.context_id
from {{ ref('int_label') }} l
join {{ ref('int_context_feature') }} f on f.accession = l.accession and f.context_id = l.context_id
where l.label_filed is distinct from f.identifier_label
