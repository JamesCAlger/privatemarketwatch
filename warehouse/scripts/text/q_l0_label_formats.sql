-- Text slice L measurement 1, 2026-11-26: label formats per fund and quarter, published positions.
-- Label = int_context_feature.identifier_label (the InvestmentIdentifierAxis typed member text).
-- Format key, built from separators and markers only (not a parse):
--   aff   = a trailing pipe segment naming an affiliation ("Non-Affiliated Issuer", "Non-controlled/non-affiliated")
--   pN    = pipes left after the affiliation segment is removed
--   num   = a trailing 1-2 digit row number
--   dash  = " - " present;  comma = last comma segment names an instrument word;  itype = "Investment Type" marker
-- Read-only.
with p as (
    select pp.cik, pp.report_date, pp.accession, pp.context_id, cf.identifier_label as label
    from int_page_position pp
    join int_context_feature cf using (accession, context_id)
    where pp.is_published
)
, f as (
    select *
        , regexp_matches(label, '(?i)\|\s*[^|]*(affiliat|controlled)[^|]*$') as aff
        , trim(regexp_replace(label, '(?i)\s*\|\s*[^|]*(affiliat|controlled)[^|]*$', '')) as l
    from p
)
, g as (
    select *
        , length(l) - length(replace(l, '|', '')) as pipes
        , regexp_matches(l, '\s\d{1,2}$') as num
        , l like '% - %' as dash
        , regexp_matches(regexp_extract(l, ',\s*([^,|]*)$', 1), '(?i)(loan|notes?|units?|stock|shares|interests?|warrants?|preferred|equity|partnership|certificates?|bonds?)') as comma
        , l like '%Investment Type%' as itype
    from f
)
select cik
    , (case when aff then 'aff ' else '' end) || 'p' || least(pipes, 3) || (case when num then ' num' else '' end)
      || (case when dash then ' dash' else '' end) || (case when comma then ' comma' else '' end) || (case when itype then ' itype' else '' end) as fmt
    , min(report_date) as first_q, max(report_date) as last_q, count(distinct report_date) as quarters
    , count(*) as positions, count(distinct label) as labels
    , any_value(left(label, 100)) as example
from g group by 1, 2 having count(*) >= 20 order by 1, positions desc
