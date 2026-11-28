-- Text slice L task L6 part B: do the two accepted_by_check rules (units 4d0ca742c2eebe2b and 4d4972ef999c0d7d, forward patterns) fit the cores of each other's unit?
-- If both were written to the wrapper, a core that fits both would match two rules and become unparsed (ambiguous). Read-only.
with p as (
    select unit_key, pattern, valid_from, valid_to from int_text_name_proposal_rule where run_id = '2026-11-27_labels_run1' and run_order = 'fwd' and usable
        and unit_key in ('4d0ca742c2eebe2b', '4d4972ef999c0d7d')
), c as (
    select distinct unit_key as core_unit, core, report_date from int_text_name_unit_member where unit_key in ('4d0ca742c2eebe2b', '4d4972ef999c0d7d')
)
select p.unit_key as rule_unit, c.core_unit, count(*) filter (where regexp_full_match(c.core, p.pattern)) as cores_fitting, count(*) as cores
    , any_value(p.valid_from) as valid_from, any_value(p.valid_to) as valid_to
from p cross join c group by 1, 2 order by 1, 2;
