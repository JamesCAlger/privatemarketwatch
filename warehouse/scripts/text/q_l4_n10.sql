-- Text slice L task L4 (constraint N10, counted not blocking): page issuer texts with no letter, with a footnote mark left,
-- with an affiliation word (the seed's own affiliation pattern, without its pipe), or with a leftover empty bracket pair.
-- Read-only.
with a as (select pattern from label_part_pattern where part = 'affiliation'), m as (select pattern from page_name_mark_pattern)
select right(n.cik, 4) as fund, count(*) as with_issuer
    , count(*) filter (where not regexp_matches(n.issuer_text, '[A-Za-z]')) as no_letter
    , count(*) filter (where regexp_matches(n.issuer_text, m.pattern)) as mark_left
    , count(*) filter (where regexp_matches(n.issuer_text, replace(a.pattern, '\|\s*', ''))) as affiliation_word
    , count(*) filter (where regexp_matches(n.issuer_text, '\(\s*\)')) as empty_bracket
    , count(*) filter (where n.issuer_text <> trim(n.issuer_text) or regexp_matches(n.issuer_text, '\s{2,}')) as bad_space
from int_page_name_cell n cross join a cross join m where n.issuer_text is not null group by 1 order by 1
