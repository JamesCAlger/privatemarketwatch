-- Text slice L task L8 (2026-11-28): the brand and legal-name pairs of the wrapper copy whose issuer strip rule has the pair shape
-- (dispatch.issuer_name_strip_re: "^Brand\ (?=Legal Name$)" alternatives; 733 of them) as a TEST SET, not a rule (owner question 7: no
-- model reads the pairs to produce a value). A pair is "found" in a position where the position's filed label contains "Brand Legal name"
-- (case ignored). For each found pair on a published position: does the printed heading of level 0 equal the brand and does the page's
-- issuer (the read's page value) equal the legal name? Equality ignores case and runs of white space; "loose" also ignores punctuation
-- (letters and digits only). Run from the warehouse folder (the wrapper copy is read by path). Read-only.
-- Output 1 (this file): the summary. Output 2: q_l8_apollo_pair_misses.sql (the pairs with a miss).
with w as (
    select json_extract_string(content, '$.cik') as cik, json_extract_string(content, '$.dispatch.issuer_name_strip_re') as strip
    from read_text('wrappers/[0-9]*.json')
    where json_extract_string(content, '$.dispatch.issuer_name_strip_re') like '%(?=%$)%'
)
, pair as (
    select cik
        , regexp_replace(b, '\\(.)', '\1', 'g') as brand
        , regexp_replace(l, '\\(.)', '\1', 'g') as legal
    from (
        select cik
            , unnest(regexp_extract_all(strip, '\^((?:\\.|[^\\|])+?)\\ \(\?=', 1)) as b
            , unnest(regexp_extract_all(strip, '\(\?=((?:\\.|[^\\|])+?)\$\)', 1)) as l
        from w
    )
)
, pos as (
    select l.cik, l.accession, l.context_id, l.label_filed
        , r.value as page_issuer
        , max(h.text) filter (where h.heading_level = 0) as h0
    from int_label l
    join int_text_name_read r on r.accession = l.accession and r.context_id = l.context_id and r.part = 'issuer' and r.level is null
        and r.source = 'page' and r.is_published
    left join int_position_heading h on h.accession = l.accession and h.context_id = l.context_id and h.is_published
    where l.cik in (select cik from w)
    group by 1, 2, 3, 4, 5
)
, found as (
    select p.cik, p.brand, p.legal, s.accession, s.context_id, s.page_issuer, s.h0
        , lower(trim(regexp_replace(coalesce(s.h0, ''), '\s+', ' ', 'g'))) = lower(trim(regexp_replace(p.brand, '\s+', ' ', 'g'))) as brand_ok
        , lower(trim(regexp_replace(s.page_issuer, '\s+', ' ', 'g'))) = lower(trim(regexp_replace(p.legal, '\s+', ' ', 'g'))) as legal_ok
        , regexp_replace(lower(coalesce(s.h0, '')), '[^a-z0-9]', '', 'g') = regexp_replace(lower(p.brand), '[^a-z0-9]', '', 'g') as brand_loose
        , regexp_replace(lower(s.page_issuer), '[^a-z0-9]', '', 'g') = regexp_replace(lower(p.legal), '[^a-z0-9]', '', 'g') as legal_loose
    from pair p
    join pos s on s.cik = p.cik and strpos(lower(s.label_filed), lower(p.brand || ' ' || p.legal)) > 0
)
select (select count(*) from pair) as pairs
    , (select count(distinct (brand, legal)) from found) as pairs_found_in_a_label
    , count(*) as pair_position_matches
    , count(distinct (accession, context_id)) as positions
    , count(*) filter (where brand_ok and legal_ok) as both_equal
    , count(*) filter (where brand_ok and not legal_ok) as brand_only
    , count(*) filter (where legal_ok and not brand_ok) as legal_only
    , count(*) filter (where not brand_ok and not legal_ok) as neither
    , count(*) filter (where brand_loose and legal_loose) as both_loose
    , count(distinct (brand, legal)) filter (where not (brand_ok and legal_ok)) as pairs_with_a_miss
    , count(distinct (brand, legal)) filter (where brand_ok and legal_ok) as pairs_with_a_hit
from found
