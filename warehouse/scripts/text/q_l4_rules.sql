-- Text slice L task L4: the label_source rules per fund with dates, columns, carry and cut, and the published positions each
-- reads (all quarters). Read-only.
select right(r.cik, 4) as fund, r.valid_from, r.valid_to, r.carry, r.issuer_column, r.instrument_column
    , r.cut_separator is not null as has_cut, r.source_grade, count(n.context_id) as positions
    , substr(r.table_signature, 1, 60) as table_signature
from int_page_name_rule r left join int_page_name_cell n on n.rule_id = r.rule_id
group by all order by 1, 2
