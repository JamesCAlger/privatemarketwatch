-- Text slice L task L1: the label is the label as filed on every row without a relabel, and differs from it on every
-- row with one. Ceiling 0: a label changed by anything but a listed correction would be a silent rewrite (spec 19-T1:
-- the label is never changed except by a relabel).
select accession, context_id, label_filed, label, relabel_correction_id, 'label changed without a relabel' as problem
from {{ ref('int_label') }}
where relabel_correction_id is null and label is distinct from label_filed
union all
select accession, context_id, label_filed, label, relabel_correction_id, 'relabel that changes nothing'
from {{ ref('int_label') }}
where relabel_correction_id is not null and label is not distinct from label_filed
