-- Text slice F task FM (2026-12-09): the 50 items of the model-test pilot. Distinct footnote texts (by text_sha256, the first filing that
-- prints the wording) of the five funds, 10 per fund, spread over keyword groups so every status has candidates and the texts no keyword
-- matches are in too. A keyword is a sampling device, NOT a label: no model sees kw_* and no score uses it. Deterministic: within a fund
-- and group the texts are taken in text_sha256 order. Quota per fund: non-accrual 2, restricted 2, qualifying 2, PIK 1, unfunded 1, none 2;
-- where a fund has fewer texts in a group than its quota, the fund is filled to 10 from its 'none' group. Read only.
with acc as (
    select distinct accession_number as accession, cik from stg_holdings
    where cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
)

, texts as (
    select a.cik, n.text_sha256, min(n.accession) as accession, count(distinct n.accession) as filings_with_wording
    from stg_filed_footnote n
    join acc a using (accession)
    group by 1, 2
)

, one as (
    select t.cik, t.text_sha256, t.accession, t.filings_with_wording, min(n.footnote_id) as footnote_id, any_value(n.text) as text
        , any_value(n.text_length) as text_length
    from texts t
    join stg_filed_footnote n on n.accession = t.accession and n.text_sha256 = t.text_sha256
    group by 1, 2, 3, 4
)

, flagged as (
    select *
        , regexp_matches(lower(text), 'non-?\s?accrual') as kw_nonaccrual
        , regexp_matches(lower(text), 'restricted') as kw_restricted
        , regexp_matches(lower(text), 'qualifying') as kw_qualifying
        , regexp_matches(lower(text), 'pik|payment[- ]in[- ]kind|paid[- ]in[- ]kind') as kw_pik
        , regexp_matches(lower(text), 'unfunded|undrawn|delayed draw') as kw_unfunded
    from one
)

, grouped as (
    select *
        , case when kw_nonaccrual then 'nonaccrual' when kw_pik then 'pik' when kw_unfunded then 'unfunded'
               when kw_restricted then 'restricted' when kw_qualifying then 'qualifying' else 'none' end as sample_group
    from flagged
)

, ranked as (
    select *
        , row_number() over (partition by cik, sample_group order by text_sha256) as rn
        , case sample_group when 'pik' then 1 when 'unfunded' then 1 else 2 end as quota
    from grouped
)

, deficit as (
    select cik, 10 - count(*) filter (where rn <= quota) as missing
    from ranked
    group by 1
)

select
    'F' || substr(r.cik, 6) || '-' || substr(r.text_sha256, 1, 8) as item_id
    , r.cik
    , r.accession
    , r.footnote_id
    , r.sample_group
    , r.kw_nonaccrual, r.kw_restricted, r.kw_qualifying, r.kw_pik, r.kw_unfunded
    , r.filings_with_wording
    , r.text_length
    , r.text
from ranked r
join deficit d on d.cik = r.cik
where r.rn <= r.quota or (r.sample_group = 'none' and r.rn <= r.quota + d.missing)
order by r.cik, r.sample_group, r.text_sha256
