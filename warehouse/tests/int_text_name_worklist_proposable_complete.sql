-- Text slice L task L6: what the worklist says is proposable has a bundle, and nothing else has one; the label_unparsed units hold exactly the
-- published unparsed labels of int_label_outcome. Returns a row for: a proposable label_split unit with no bundle; a bundle for a unit that is
-- not a proposable unit; a label_unparsed unit whose rows_in_unit differs from the members it counts; and a published unparsed label with no member.
-- Ceiling 0 for each.
select w.unit_key, 'proposable_without_bundle' as problem
from {{ ref('int_text_name_worklist') }} w
left join {{ ref('int_text_name_bundle') }} b on b.unit_key = w.unit_key
where w.proposable and w.proposal_kind = 'label_split' and b.unit_key is null
union all
select b.unit_key, 'bundle_for_a_unit_that_is_not_proposable'
from {{ ref('int_text_name_bundle') }} b
left join {{ ref('int_text_name_worklist') }} w on w.unit_key = b.unit_key and w.proposable and w.proposal_kind = 'label_split'
where w.unit_key is null
union all
select w.unit_key, 'rows_in_unit_differs_from_members'
from {{ ref('int_text_name_worklist') }} w
join (select unit_key, count(*) as n from {{ ref('int_text_name_unit_member') }} group by 1) m on m.unit_key = w.unit_key
where w.unit_kind = 'label_unparsed' and w.rows_in_unit <> m.n
union all
select o.accession || '|' || o.context_id, 'unparsed_published_label_without_member'
from {{ ref('int_label_outcome') }} o
left join {{ ref('int_text_name_unit_member') }} m on m.accession = o.accession and m.context_id = o.context_id
where o.outcome = 'unparsed' and o.is_published and m.accession is null
