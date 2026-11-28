-- Text slice L task L6: the listing kinds of the name worklist (units a rule proposal cannot change) by positions, against their ceilings in
-- dbt_project.yml baseline_max (int_text_name_cut_refused, _instrument_differs, _head_over_cut, _known_wrong_case). Measured 2026-11-28
-- (scripts/text/q_l6_worklist.sql): 59, 17, 6 and 1 (cases). Ceiling: the measured figure for each, because a rise is a refusal or a
-- disagreement that is new and to be looked at. Each row returned is one kind over its ceiling. A baseline test (the ceilings are measured on the
-- five funds' real data; not run in the CI fixture).
with ceiling as (
    select 'cut_refused' as unit_kind, {{ var('baseline_max')['int_text_name_cut_refused'] }} as max_rows
    union all select 'instrument_differs', {{ var('baseline_max')['int_text_name_instrument_differs'] }}
    union all select 'head_over_cut', {{ var('baseline_max')['int_text_name_head_over_cut'] }}
    union all select 'known_wrong_case', {{ var('baseline_max')['int_text_name_known_wrong_case'] }}
)

select w.unit_kind, sum(w.rows_in_unit) as rows_in_kind, any_value(c.max_rows) as max_rows
from {{ ref('int_text_name_worklist') }} w
join ceiling c on c.unit_kind = w.unit_kind
group by 1
having sum(w.rows_in_unit) > any_value(c.max_rows)
