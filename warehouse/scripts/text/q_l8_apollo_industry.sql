-- Text slice L task L8 (2026-11-28): the industry list of the same wrapper copy (dispatch.industry_from_identifier_re, an alternation of
-- industry names, and staging.extra_industry_labels) as a TEST SET, not a rule (owner question 7). For each published position of that
-- wrapper's fund whose filed label STARTS with a name of the list (case and white space ignored; the longest name wins), does the printed
-- heading of level 1 equal that name? "loose" ignores punctuation (letters and digits only). Run from the warehouse folder. Read-only.
-- Part 1 (this file, summary): by_kind = tested (the label starts with a listed name), not_tested (no listed name starts the label).
-- Part 2 (q_l8_apollo_industry_misses.sql): the (listed name, heading 1) pairs that are not equal.
with w as (
    select json_extract_string(content, '$.cik') as cik
        , json_extract_string(content, '$.dispatch.industry_from_identifier_re') as ind_re
        , json_extract_string(content, '$.dispatch.issuer_name_strip_re') as strip
        , content
    from read_text('wrappers/[0-9]*.json')
    where json_extract_string(content, '$.dispatch.issuer_name_strip_re') like '%(?=%$)%'
)
, listed as (
    select cik, regexp_replace(regexp_replace(a, '\\s\+', ' ', 'g'), '\\(.)', '\1', 'g') as industry, 'industry_from_identifier_re' as source
    from (
        select cik, unnest(string_split(regexp_extract(ind_re, '^\(\?i\)\^\\s\*\((.*)\)\\s$', 1), '|')) as a from w
    )
    union
    select cik, trim(both '"' from cast(e as varchar)), 'extra_industry_labels'
    from (select cik, unnest(json_extract(content, '$.staging.extra_industry_labels')::json[]) as e from w)
)
, pos as (
    select l.cik, l.accession, l.context_id
        , lower(trim(regexp_replace(l.label_filed, '\s+', ' ', 'g'))) as label_n
        , max(h.text) filter (where h.heading_level = 1) as h1
    from int_label l
    join int_page_name_cell pg on pg.accession = l.accession and pg.context_id = l.context_id
    left join int_position_heading h on h.accession = l.accession and h.context_id = l.context_id and h.is_published
    where l.cik in (select cik from w)
    group by 1, 2, 3, 4
)
, hit as (
    select p.*, ls.industry
        , row_number() over (partition by p.accession, p.context_id order by length(ls.industry) desc) as rk
    from pos p
    join (select distinct cik, industry from listed) ls on ls.cik = p.cik and starts_with(p.label_n, lower(ls.industry) || ' ')
)
, tested as (
    select *
        , lower(trim(regexp_replace(coalesce(h1, ''), '\s+', ' ', 'g'))) = lower(industry) as equal_
        , regexp_replace(lower(coalesce(h1, '')), '[^a-z0-9]', '', 'g') = regexp_replace(lower(industry), '[^a-z0-9]', '', 'g') as loose_
    from hit where rk = 1
)
select (select count(distinct industry) from listed) as listed_names
    , (select count(*) from pos) as published_positions
    , count(*) as tested_positions
    , (select count(*) from pos) - count(*) as not_tested_positions
    , count(*) filter (where equal_) as heading1_equal
    , count(*) filter (where loose_ and not equal_) as heading1_equal_loose_only
    , count(*) filter (where not loose_) as heading1_not_equal
    , count(*) filter (where h1 is null) as no_heading1
    , count(distinct industry) as names_used
    , count(distinct industry) filter (where not equal_) as names_with_a_miss
from tested
