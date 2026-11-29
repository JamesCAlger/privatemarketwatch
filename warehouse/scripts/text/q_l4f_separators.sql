-- Text slice L task L4 fix round 1: in published positions of rules that cut at a separator, how many issuer cells hold the
-- separator 0, 1, 2 or more times; and examples of cells with two or more. Read-only.
with c as (
    select n.cik, n.report_date, n.issuer_text as cell, r.cut_separator as sep
    from int_page_name_cell n join int_page_name_rule r on r.rule_id = n.rule_id where r.cut_separator is not null
)
select right(cik, 4) as fund, length(cell) - length(replace(cell, sep, '')) > 0 as has_sep
    , (length(cell) - length(replace(cell, sep, ''))) / length(sep) as n_sep, count(*) as cells, min(cell) as example
from c group by 1, 2, 3 order by 1, 3
