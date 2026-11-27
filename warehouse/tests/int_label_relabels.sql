-- Text slice L task L1: the relabels int_label applies are exactly the applied relabels of int_correction_application
-- (step label); their number and the number of filings they sit in are the measured ones (vars label_relabels_applied
-- and label_relabels_filings: 202 relabels in one filing, measured 2026-11-27); and each label is the
-- correction's text with the filed label kept beside it. Ceiling 0 problems. The counts are exact, not ceilings: a
-- different number means a different set of corrections, and the list of 202 would no longer be the one applied.
with applied as (
    select correction_id, accession, context_id, value_before, value_after
    from {{ ref('int_correction_application') }}
    where step = 'label' and outcome = 'applied'
)

select 'applied relabel missing from int_label' as problem, a.correction_id, a.accession, a.context_id
from applied a
anti join {{ ref('int_label') }} l
    on l.accession = a.accession and l.context_id = a.context_id and l.relabel_correction_id = a.correction_id
union all
select 'int_label relabel without an applied correction', l.relabel_correction_id, l.accession, l.context_id
from {{ ref('int_label') }} l
anti join (
    select correction_id, accession, context_id from applied
    union all
    -- a relabel on a context that is not a position: int_label applies it, the application records it rejected
    select correction_id, accession, context_id from {{ ref('int_correction_application') }}
    where step = 'label' and outcome = 'rejected' and reason = 'target_not_position'
) a
    on a.correction_id = l.relabel_correction_id and a.accession = l.accession and a.context_id = l.context_id
where l.relabel_correction_id is not null
union all
select 'label is not the correction text, or label_filed is not the label before', a.correction_id, a.accession,
    a.context_id
from applied a
join {{ ref('int_label') }} l on l.accession = a.accession and l.context_id = a.context_id
where l.label is distinct from a.value_after or l.label_filed is distinct from a.value_before
{% if not var('ci_fixture', false) %}
-- (the two exact counts are of the real data; the CI fixture has one invented relabel)
union all
select 'relabel count is not {{ var("label_relabels_applied") }}', null, null, null
from {{ ref('int_label') }}
where relabel_correction_id is not null
having count(*) <> {{ var('label_relabels_applied') }}
union all
select 'relabel filing count is not {{ var("label_relabels_filings") }}', null, null, null
from {{ ref('int_label') }}
where relabel_correction_id is not null
having count(distinct accession) <> {{ var('label_relabels_filings') }}
{% endif %}
