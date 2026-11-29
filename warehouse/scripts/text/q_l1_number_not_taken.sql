-- Text slice L task L1, 2026-11-27: published positions whose label ends in 1-2 digits (affiliation segment cut off)
-- where int_label takes no row number, by why: shape excluded (tranche or series), held (the page prints it), or the
-- character before the digits is not one the pattern accepts (a digit, hyphen, slash and so on). Read-only.
with x as (
    select right(l.cik, 4) as fund, l.label, l.row_number, l.row_number_shape_excluded as shp, l.row_number_held as held
        , regexp_replace(l.label, '(?i)\s*\|\s*((non-|no-)?controlled[ /-]*(non-|no-)?affiliat(ed|es)( (issuer|user))?|(non-|no-)?affiliated (issuer|user)).*$', '') as pre
    from int_label l join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id
    where pp.is_published
)
select fund
    , case when shp then 'shape excluded' when held is not null then 'page prints it'
           else 'char before: ' || regexp_extract(trim(pre), '([^0-9])\d{1,2}$', 1) end as why
    , count(*) as pos, count(distinct label) as labels, any_value(right(trim(pre), 22)) as example
from x
where row_number is null and regexp_matches(trim(pre), '\d{1,2}$')
group by 1, 2 order by 1, 3 desc
