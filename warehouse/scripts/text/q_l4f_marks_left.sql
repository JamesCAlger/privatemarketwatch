-- Text slice L task L4 fix round 1 (item 4): digit brackets LEFT in the page issuer and instrument text (a bracket inside a name; the
-- trailing rule leaves it), per fund, with examples. And the cells where the old any-position pattern would have removed more than
-- the trailing one: text with a digit bracket left. Read-only.
select right(cik, 4) as fund
    , count(*) filter (where regexp_matches(issuer_text, '\(\s*\d{1,3}\s*\)')) as issuer_left
    , count(*) filter (where regexp_matches(instrument_text, '\(\s*\d{1,3}\s*\)')) as instrument_left
    , min(issuer_text) filter (where regexp_matches(issuer_text, '\(\s*\d{1,3}\s*\)')) as issuer_example
    , min(instrument_text) filter (where regexp_matches(instrument_text, '\(\s*\d{1,3}\s*\)')) as instrument_example
from int_page_name_cell group by 1 order by 1
