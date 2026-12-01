-- T11: the production-only misses (production does not tie, this layer does) and the both-miss blocks where the two
-- differences differ, with the members production has no row for. Read-only.
select cik, report_date, comparison, row_index, level, left(printed_label, 50) as label, filed_value
    , our_difference, production_difference, production_difference_units as prod_units
    , members_no_production_row as no_prod, no_production_row_value as no_prod_value
    , members_value_differs as differs, prod_rows_in_span_not_member as span_nm, prod_only_rows_in_span_not_member as span_po
    , no_production_row_contexts
from cmp_block
where comparison = 'production_only_miss' or (comparison = 'both_miss' and production_difference <> our_difference)
order by cik, report_date, row_index
