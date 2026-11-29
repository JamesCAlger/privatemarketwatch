-- L11 fix round 1 (controller ruling 38): where the read's label value is the whole-label fallback (the label is unparsed), N4, N5 and N8 are
-- not applicable with reason label_unparsed_listed; the row stays visible and the position must be counted in the unparsed listing. One-way
-- link, ceiling 0: every such row is a member of a label_unparsed unit (int_text_name_unit_member, the positions the worklist counts), and
-- no such row has a difference kind or a held row (int_text_name_held). Counts per fund: docs/baseline_text_label_2026-11-27.md section 12.11.
with na as (
    select accession, context_id, constraint_name
    from {{ ref('int_text_name_constraint') }}
    where reason = 'label_unparsed_listed'
)

select n.accession, n.context_id, n.constraint_name, 'not in the unparsed listing' as problem
from na n
anti join {{ ref('int_text_name_unit_member') }} m on m.accession = n.accession and m.context_id = n.context_id
union all
select n.accession, n.context_id, n.constraint_name, 'not applicable row has a held row'
from na n
join {{ ref('int_text_name_held') }} h on h.accession = n.accession and h.context_id = n.context_id and h.constraint_name = n.constraint_name
union all
select c.accession, c.context_id, c.constraint_name, 'label_unparsed_listed on a result other than not_applicable'
from {{ ref('int_text_name_constraint') }} c
where c.reason = 'label_unparsed_listed' and c.result <> 'not_applicable'
