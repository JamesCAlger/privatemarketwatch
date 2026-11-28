-- Text slice L task L7: constraint by fund (all quarters): rows, pass, fail, not applicable. Evaluated = pass + fail. Read-only.
-- N1 is over every label (published or not); the others over published positions. Query for baseline section 7 table 1.
select constraint_name, right(cik, 4) as fund, count(*) as n_rows
    , count(*) filter (where result = 'pass') as pass, count(*) filter (where result = 'fail') as fail
    , count(*) filter (where result = 'not_applicable') as not_applicable
from int_text_name_constraint
group by 1, 2 order by 1, 2;
