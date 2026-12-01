-- Task T2: every aggregate of int_source_row by fund, rule, pattern and whether it carries dimensions other than the
-- investment identifier. Describes what rules 4 to 6 state, to derive their level. Read-only.
select s.cik, s.role_rule, coalesce(s.rule_id, '-') as rule_id
    , len(cf.other_axes) as other_axis_count
    , cf.has_identifier_member
    , count(*) as contexts
    , count(*) filter (where cf.fair_value is null) as fair_value_null
    , any_value(cf.identifier_label) as example_label
    , any_value(array_to_string(cf.other_axes, ',')) as example_axes
from int_source_row s
join int_context_feature cf on cf.accession = s.accession and cf.context_id = s.context_id
where s.role = 'aggregate'
group by all
order by 1, 2, 3, 4
