-- Text slice C task C3 (controller ruling 8): every non-empty parent of seed class_category is a value of the list, is not the
-- value itself, and is itself a parent (has no parent of its own: one level only). Ceiling 0, error: a parent that is not in
-- the list would make task C4's refinement rule (a child cell value refines its parent heading value) point at nothing.
select c.value, c.parent, 'parent not in the list, the value itself, or a child' as problem
from {{ ref('class_category') }} c
left join {{ ref('class_category') }} p on p.value = c.parent
where c.parent is not null and trim(c.parent) <> ''
  and (p.value is null or c.parent = c.value or (p.parent is not null and trim(p.parent) <> ''))
