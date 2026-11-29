-- L10: name corrections as the application records them (step text), and cmp_name by fund. Run against warehouse/target/warehouse.duckdb after the full build.
select field, coalesce(outcome, '') || '|' || coalesce(reason, '') as outcome_reason, count(*) as n
from int_correction_application where step = 'text' group by 1, 2 order by 1, 2;
select cik, field, coalesce(cause, result) as key, count(*) as n from cmp_name
where coalesce(cause, result) in ('old_wrong', 'not_yet_explained', 'production_cuts_where_page_rule_refuses', 'empty_in_production', 'malformed_label', 'production_keeps_heading_text')
group by 1, 2, 3 order by 3, 1, 2;
select field, count(*) as rows_compared, count(*) filter (where result = 'equal') as equal, count(*) filter (where result = 'both_empty') as both_empty
    , count(*) filter (where cause is not null) as with_cause
from cmp_name group by 1 order by 1;
select cik, count(*) as published_positions from int_page_name_cell group by 1 order by 1;
