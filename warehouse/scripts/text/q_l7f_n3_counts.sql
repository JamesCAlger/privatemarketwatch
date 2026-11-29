-- Text slice L task L7 fix round 1, item 7: N3 after the instrument check was added: per fund, evaluated (positions with a page issuer or a page instrument),
-- pass, fail, not applicable. Read-only.
select right(cik, 4) as fund, count(*) as n_rows
    , count(*) filter (where result <> 'not_applicable') as evaluated
    , count(*) filter (where result = 'pass') as pass, count(*) filter (where result = 'fail') as fail
    , count(*) filter (where result = 'not_applicable') as not_applicable
from int_text_name_constraint where constraint_name = 'N3_page_part_source' group by 1 order by 1;
