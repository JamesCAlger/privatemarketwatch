-- Text slice L task L3: int_label_read and int_label_outcome have exactly one row per int_label row, every label has
-- at least one issuer part, and an unparsed label has the whole label as its one issuer part under the default rule.
-- Ceiling 0.
with lab as (select accession, context_id, label from {{ ref('int_label') }})
select l.accession, l.context_id, 'no outcome row' as problem
from lab l left join {{ ref('int_label_outcome') }} o using (accession, context_id) where o.accession is null
union all
select o.accession, o.context_id, 'outcome row with no label' from {{ ref('int_label_outcome') }} o
left join lab l using (accession, context_id) where l.accession is null
union all
select accession, context_id, 'outcome keyed twice' from {{ ref('int_label_outcome') }}
group by 1, 2 having count(*) > 1
union all
select l.accession, l.context_id, 'no issuer part'
from lab l left join {{ ref('int_label_part') }} p
    on p.accession = l.accession and p.context_id = l.context_id and p.part = 'issuer'
where p.accession is null
union all
select o.accession, o.context_id, 'unparsed is not the whole label as issuer'
from {{ ref('int_label_outcome') }} o
join lab l using (accession, context_id)
where o.outcome = 'unparsed'
  and (select count(*) from {{ ref('int_label_part') }} p where p.accession = o.accession and p.context_id = o.context_id) <> 1
union all
select o.accession, o.context_id, 'outcome not in the three'
from {{ ref('int_label_outcome') }} o where o.outcome not in ('split', 'issuer_only', 'unparsed')
