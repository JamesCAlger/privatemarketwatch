-- Text slice F task F1 (2026-12-10): for the fund that prints markers both in a marker column and beside the company name,
-- which footnote wordings are printed where. Read only. One row per wording family (the draft family function of
-- q_f0_5_wording_families.sql). company_cell: markers at the end of the issuer cell on the position's own row
-- (end_of_cell) or carried from the issuer's row (issuer_row). marker_column: own_cell.
-- A family printed only beside the company name is a candidate 'about the issuer' footnote; the ruling is task F2.
with m as (
    select k.accession, k.context_id, k.mark_place, f.footnote_key, f.footnote_id is not null as is_tagged
        , regexp_replace(regexp_replace(regexp_replace(lower(f.text), '^\(\s*[0-9]{1,3}\s*\)\s*', ''),
            'january|february|march|april|may|june|july|august|september|october|november|december', 'M', 'g'),
            '[0-9][0-9,.]*', '#', 'g') as family
        , f.text
    from int_footnote_mark k
    join int_footnote_printed f on f.accession = k.accession and f.list_seq = k.list_seq and f.label = k.label
    where k.cik = '0001287750'
)
select substr(md5(family), 1, 10) as family_id
    , count(distinct accession) as filings
    , count(*) filter (where mark_place = 'own_cell') as marker_column
    , count(*) filter (where mark_place = 'end_of_cell') as company_cell_own_row
    , count(*) filter (where mark_place = 'issuer_row') as company_cell_carried
    , bool_or(is_tagged) as tagged_in_some_filing
    , substr(max(text), 1, 130) as example
from m group by family
order by (count(*) filter (where mark_place <> 'own_cell')) desc, 3 desc
