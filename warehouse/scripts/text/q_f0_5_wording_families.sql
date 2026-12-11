-- Text slice F task F0 (2026-12-10): the wording families of the five funds' filed footnotes, one row per (fund, family). Read only.
-- Family = the footnote text in lower case with every month name and every digit run replaced (the function of
-- q_f0_2_full_items.sql; a draft, to be frozen and tested in F2). family_id = first 10 hex of the md5 of the family text.
-- linked_filings = filings in which the tags link the family to at least one published position (int_industry_read).
-- Keywords are a sampling device, NOT a label. in_latest / new_in_latest: present in the fund's filing of the latest report date,
-- and present there but in no earlier filing (what a rule keyed on the family would not yet cover).
with acc as (
    select accession_number as accession, cik, max(report_date) as report_date from stg_holdings
    where cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
    group by 1, 2
)

, latest as (select cik, max(report_date) as report_date from acc group by 1)

, linked as (
    select distinct ff.accession, ff.footnote_id
    from stg_filed_fact_footnote ff
    join stg_filed_fact f on f.accession = ff.accession and f.fact_id = ff.fact_id
    join int_industry_read p on p.accession = f.accession and p.context_id = f.context_id
)

, fam as (
    select
        a.cik, n.accession, a.report_date, n.footnote_id, n.text, n.text_sha256
        , regexp_replace(regexp_replace(lower(n.text),
            'january|february|march|april|may|june|july|august|september|october|november|december', 'M', 'g'),
            '[0-9][0-9,.]*', '#', 'g') as family
        , l.footnote_id is not null as is_linked
    from stg_filed_footnote n
    join acc a using (accession)
    left join linked l on l.accession = n.accession and l.footnote_id = n.footnote_id
)

select
    f.cik
    , substr(md5(f.family), 1, 10) as family_id
    , count(distinct f.accession) as filings
    , count(distinct f.accession) filter (where f.is_linked) as linked_filings
    , count(distinct f.text_sha256) as wordings
    , min(f.report_date) as first_report_date
    , max(f.report_date) as last_report_date
    , max(f.report_date) = any_value(t.report_date) as in_latest
    , min(f.report_date) = any_value(t.report_date) as new_in_latest
    , regexp_matches(f.family, 'non-?\s?accrual') as kw_nonaccrual
    , regexp_matches(f.family, 'restricted') as kw_restricted
    , regexp_matches(f.family, 'qualifying') as kw_qualifying
    , regexp_matches(f.family, 'pik|payment[- ]in[- ]kind|paid[- ]in[- ]kind') as kw_pik
    , regexp_matches(f.family, 'unfunded|undrawn|delayed draw') as kw_unfunded
    , length(f.family) as family_length
    , substr(arg_max(f.text, f.report_date), 1, 300) as latest_text_300
from fam f
join latest t on t.cik = f.cik
group by f.cik, f.family
order by f.cik, linked_filings desc, filings desc, family_id
