-- Text slice F task FM (2026-12-09): the items of the full model test, about 200 footnote texts, 40 per fund, none of them a wording the
-- pilot held. Texts are first grouped into WORDING FAMILIES (lower case, every digit run and month name replaced), because a footnote
-- reworded only by its date or its amounts each quarter would otherwise fill the sample (the pilot held "Loan was on non-accrual status as
-- of <date>" six times). One text per family: the first by text_sha256. A family the pilot sampled is left out (docs/fm_pilot_items.csv,
-- read by path relative to the warehouse folder), so the questions, which were reworded after the pilot, are tested on wording they were
-- not written from. Keyword groups spread the sample; a keyword is a sampling device, NOT a label, and is never sent to a model.
-- Quota per fund: non-accrual 6, unfunded 5, restricted 5, qualifying 5, PIK 3, none 16; a fund short in a group is filled to 40 from
-- its 'none' families. Deterministic (text_sha256 order). Read only.
with acc as (
    select distinct accession_number as accession, cik from stg_holdings
    where cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
)

, fam as (
    select
        a.cik, n.accession, n.footnote_id, n.text, n.text_length, n.text_sha256
        , regexp_replace(regexp_replace(lower(n.text),
            'january|february|march|april|may|june|july|august|september|october|november|december', 'M', 'g'),
            '[0-9][0-9,.]*', '#', 'g') as family
    from stg_filed_footnote n
    join acc a using (accession)
)

, pilot as (
    select distinct
        regexp_replace(regexp_replace(lower("text"),
            'january|february|march|april|may|june|july|august|september|october|november|december', 'M', 'g'),
            '[0-9][0-9,.]*', '#', 'g') as family
    from read_csv('docs/fm_pilot_items.csv', header = true, all_varchar = true)
)

, one as (
    select cik, family, count(distinct accession) as filings_with_family, count(distinct text_sha256) as wordings
        , arg_min(text, text_sha256) as text, min(text_sha256) as text_sha256
        , arg_min(accession, text_sha256) as accession, arg_min(footnote_id, text_sha256) as footnote_id
        , arg_min(text_length, text_sha256) as text_length
    from fam
    where family not in (select family from pilot)
    group by 1, 2
)

, grouped as (
    select *
        , regexp_matches(lower(text), 'non-?\s?accrual') as kw_nonaccrual
        , regexp_matches(lower(text), 'restricted') as kw_restricted
        , regexp_matches(lower(text), 'qualifying') as kw_qualifying
        , regexp_matches(lower(text), 'pik|payment[- ]in[- ]kind|paid[- ]in[- ]kind') as kw_pik
        , regexp_matches(lower(text), 'unfunded|undrawn|delayed draw') as kw_unfunded
    from one
)

, ranked as (
    select *
        , case when kw_nonaccrual then 'nonaccrual' when kw_pik then 'pik' when kw_unfunded then 'unfunded'
               when kw_restricted then 'restricted' when kw_qualifying then 'qualifying' else 'none' end as sample_group
    from grouped
)

, numbered as (
    select *
        , row_number() over (partition by cik, sample_group order by text_sha256) as rn
        , case sample_group when 'nonaccrual' then 6 when 'pik' then 3 when 'none' then 16 else 5 end as quota
    from ranked
)

, deficit as (
    select cik, 40 - count(*) filter (where rn <= quota) as missing
    from numbered
    group by 1
)

select
    'G' || substr(r.cik, 6) || '-' || substr(r.text_sha256, 1, 8) as item_id
    , r.cik
    , r.accession
    , r.footnote_id
    , r.sample_group
    , r.kw_nonaccrual, r.kw_restricted, r.kw_qualifying, r.kw_pik, r.kw_unfunded
    , r.filings_with_family
    , r.wordings
    , r.text_length
    , r.text
from numbered r
join deficit d on d.cik = r.cik
where r.rn <= r.quota or (r.sample_group = 'none' and r.rn <= r.quota + d.missing)
order by r.cik, r.sample_group, r.text_sha256
